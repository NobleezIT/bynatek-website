BEGIN;

CREATE FUNCTION public.create_academy_enrollment(p_registration_id uuid, p_discount_amount numeric, p_discount_reason text, p_instalments_allowed boolean, p_required_initial_payment numeric) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE r public.course_registrations%ROWTYPE; c public.course_cohorts%ROWTYPE; v_id uuid := gen_random_uuid(); fee numeric; initial numeric;
BEGIN
 PERFORM private.require_academy_permission('academy.enrollments.manage');
 PERFORM private.lock_academy_integrity();
 SELECT * INTO r FROM public.course_registrations WHERE id=p_registration_id;
 IF NOT FOUND OR r.status <> 'approved' THEN RAISE EXCEPTION 'Approved registration required.' USING ERRCODE='23514'; END IF;
 PERFORM private.require_academy_customer(r.customer_id);
 IF NOT EXISTS (SELECT 1 FROM public.academy_participants WHERE id=r.participant_id AND is_active) THEN RAISE EXCEPTION 'Active participant required.' USING ERRCODE='23514'; END IF;
 SELECT * INTO STRICT c FROM public.course_cohorts WHERE id=r.cohort_id;
 IF c.status NOT IN ('registration_open','registration_closed') THEN RAISE EXCEPTION 'Cohort unavailable for enrolment.' USING ERRCODE='23514'; END IF;
 IF p_discount_amount IS NULL OR p_discount_amount < 0 OR p_discount_amount > c.fee OR p_discount_amount <> round(p_discount_amount,2) OR p_instalments_allowed IS NULL THEN RAISE EXCEPTION 'Invalid financial agreement.' USING ERRCODE='22023'; END IF;
 IF p_discount_amount > 0 THEN
   PERFORM private.require_academy_permission('academy.fees.manage');
   PERFORM private.require_academy_super_admin();
   IF nullif(btrim(p_discount_reason),'') IS NULL THEN RAISE EXCEPTION 'Discount reason required.' USING ERRCODE='22023'; END IF;
 ELSIF nullif(btrim(p_discount_reason),'') IS NOT NULL THEN RAISE EXCEPTION 'Discount reason without discount.' USING ERRCODE='22023'; END IF;
 fee := c.fee-p_discount_amount;
 IF p_instalments_allowed THEN
   IF NOT c.instalments_allowed OR p_required_initial_payment IS NULL OR p_required_initial_payment <= 0 OR p_required_initial_payment >= fee OR p_required_initial_payment < c.minimum_initial_payment OR p_required_initial_payment <> round(p_required_initial_payment,2) THEN RAISE EXCEPTION 'Invalid instalment agreement.' USING ERRCODE='22023'; END IF;
   initial := p_required_initial_payment;
 ELSE
   IF p_required_initial_payment IS NOT NULL AND p_required_initial_payment <> fee THEN RAISE EXCEPTION 'Full payment required.' USING ERRCODE='22023'; END IF;
   initial := fee;
 END IF;
 INSERT INTO public.course_enrollments(id,enrollment_reference,registration_id,cohort_id,participant_id,customer_id,original_fee,discount_amount,agreed_fee,instalments_allowed,required_initial_payment,payment_deadline,discount_reason,discount_approved_by,discount_approved_at,created_by)
 VALUES(v_id,'ENR-'||upper(replace(v_id::text,'-','')),r.id,r.cohort_id,r.participant_id,r.customer_id,c.fee,p_discount_amount,fee,p_instalments_allowed,initial,c.payment_deadline,CASE WHEN p_discount_amount>0 THEN btrim(p_discount_reason) END,CASE WHEN p_discount_amount>0 THEN auth.uid() END,CASE WHEN p_discount_amount>0 THEN clock_timestamp() END,auth.uid());
 PERFORM private.write_academy_audit_log('ACADEMY_ENROLLMENT_CREATED','course_enrollment',v_id);
 IF p_discount_amount>0 THEN PERFORM private.write_academy_audit_log('ACADEMY_DISCOUNT_APPROVED','course_enrollment',v_id); END IF;
 RETURN v_id;
END;
$$;
REVOKE ALL ON FUNCTION public.create_academy_enrollment(uuid,numeric,text,boolean,numeric) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.create_academy_enrollment(uuid,numeric,text,boolean,numeric) TO authenticated;

CREATE FUNCTION public.reserve_academy_enrollment(p_id uuid,p_expected_updated_at timestamptz) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_old public.course_enrollments%ROWTYPE; c public.course_cohorts%ROWTYPE; v_now timestamptz; v_action text;
BEGIN
 PERFORM private.require_academy_permission('academy.enrollments.manage');
 PERFORM private.lock_academy_integrity();
 SELECT * INTO v_old FROM public.course_enrollments WHERE id=p_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Enrolment not found.' USING ERRCODE='P0002'; END IF;
 IF p_expected_updated_at IS NULL OR v_old.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Record changed; reload.' USING ERRCODE='40001'; END IF;
 IF v_old.status <> 'pending_confirmation' THEN RAISE EXCEPTION 'Only pending enrolments may reserve seats.' USING ERRCODE='23514'; END IF;
 SELECT * INTO STRICT c FROM public.course_cohorts WHERE id=v_old.cohort_id;
 v_now := clock_timestamp();
 IF v_old.reservation_released_at IS NULL AND v_old.reservation_expires_at > v_now THEN
   v_action := 'ACADEMY_RESERVATION_EXTENDED';
   IF v_old.reservation_expires_at >= v_now+make_interval(hours=>c.reservation_duration_hours) THEN RAISE EXCEPTION 'Reservation cannot be extended yet.' USING ERRCODE='23514'; END IF;
 ELSE v_action := 'ACADEMY_ENROLLMENT_RESERVED'; END IF;
 UPDATE public.course_enrollments SET reserved_at=v_now,reserved_by=auth.uid(),reservation_expires_at=v_now+make_interval(hours=>c.reservation_duration_hours),reservation_released_at=NULL,reservation_released_by=NULL,reservation_release_reason=NULL WHERE id=p_id;
 PERFORM private.write_academy_audit_log(v_action,'course_enrollment',p_id);
 RETURN p_id;
END;
$$;
REVOKE ALL ON FUNCTION public.reserve_academy_enrollment(uuid,timestamptz) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.reserve_academy_enrollment(uuid,timestamptz) TO authenticated;

CREATE FUNCTION public.release_academy_reservation(p_id uuid,p_expected_updated_at timestamptz,p_reason text) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_old public.course_enrollments%ROWTYPE;
BEGIN
 PERFORM private.require_academy_permission('academy.enrollments.manage');
 PERFORM private.lock_academy_integrity();
 SELECT * INTO v_old FROM public.course_enrollments WHERE id=p_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Enrolment not found.' USING ERRCODE='P0002'; END IF;
 IF p_expected_updated_at IS NULL OR v_old.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Record changed; reload.' USING ERRCODE='40001'; END IF;
 IF v_old.status <> 'pending_confirmation' OR v_old.reserved_at IS NULL OR v_old.reservation_released_at IS NOT NULL OR nullif(btrim(p_reason),'') IS NULL THEN RAISE EXCEPTION 'Invalid reservation release.' USING ERRCODE='23514'; END IF;
 UPDATE public.course_enrollments SET reservation_released_at=clock_timestamp(),reservation_released_by=auth.uid(),reservation_release_reason=btrim(p_reason) WHERE id=p_id;
 PERFORM private.write_academy_audit_log('ACADEMY_RESERVATION_RELEASED','course_enrollment',p_id);
 RETURN p_id;
END;
$$;
REVOKE ALL ON FUNCTION public.release_academy_reservation(uuid,timestamptz,text) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.release_academy_reservation(uuid,timestamptz,text) TO authenticated;

CREATE FUNCTION public.transition_academy_enrollment(p_id uuid,p_expected_updated_at timestamptz,p_status text,p_reason text) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_old public.course_enrollments%ROWTYPE; v_now timestamptz;
BEGIN
 PERFORM private.require_academy_permission('academy.enrollments.manage');
 PERFORM private.lock_academy_integrity();
 SELECT * INTO v_old FROM public.course_enrollments WHERE id=p_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Enrolment not found.' USING ERRCODE='P0002'; END IF;
 IF p_expected_updated_at IS NULL OR v_old.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Record changed; reload.' USING ERRCODE='40001'; END IF;
 IF NOT coalesce((v_old.status='pending_confirmation' AND p_status IN ('confirmed','cancelled')) OR (v_old.status='confirmed' AND p_status IN ('in_progress','withdrawn','cancelled')) OR (v_old.status='in_progress' AND p_status IN ('completed','withdrawn','cancelled')),false) THEN RAISE EXCEPTION 'Invalid enrolment transition.' USING ERRCODE='23514'; END IF;
 IF p_status IN ('withdrawn','cancelled') AND nullif(btrim(p_reason),'') IS NULL THEN RAISE EXCEPTION 'Decision reason required.' USING ERRCODE='22023'; END IF;
 v_now := clock_timestamp();
 UPDATE public.course_enrollments SET status=p_status,
 confirmed_at=CASE WHEN p_status='confirmed' THEN v_now ELSE v_old.confirmed_at END,
 confirmed_by=CASE WHEN p_status='confirmed' THEN auth.uid() ELSE v_old.confirmed_by END,
 started_at=CASE WHEN p_status='in_progress' THEN v_now ELSE v_old.started_at END,
 started_by=CASE WHEN p_status='in_progress' THEN auth.uid() ELSE v_old.started_by END,
 completed_at=CASE WHEN p_status='completed' THEN v_now END,
 completed_by=CASE WHEN p_status='completed' THEN auth.uid() END,
 withdrawn_at=CASE WHEN p_status='withdrawn' THEN v_now END,
 withdrawn_by=CASE WHEN p_status='withdrawn' THEN auth.uid() END,
 withdrawal_reason=CASE WHEN p_status='withdrawn' THEN btrim(p_reason) END,
 cancelled_at=CASE WHEN p_status='cancelled' THEN v_now END,
 cancelled_by=CASE WHEN p_status='cancelled' THEN auth.uid() END,
 cancellation_reason=CASE WHEN p_status='cancelled' THEN btrim(p_reason) END
 WHERE id=p_id;
 PERFORM private.write_academy_audit_log(CASE WHEN p_status='in_progress' THEN 'ACADEMY_ENROLLMENT_STARTED' ELSE 'ACADEMY_ENROLLMENT_'||upper(p_status) END,'course_enrollment',p_id);
 RETURN p_id;
END;
$$;
REVOKE ALL ON FUNCTION public.transition_academy_enrollment(uuid,timestamptz,text,text) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.transition_academy_enrollment(uuid,timestamptz,text,text) TO authenticated;

COMMIT;
