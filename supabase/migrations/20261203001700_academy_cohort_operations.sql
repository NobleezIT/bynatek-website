BEGIN;

CREATE FUNCTION public.create_academy_cohort(p_course_id uuid, p_cohort_reference text, p_name text, p_delivery_mode text, p_audience_type text, p_start_date date, p_end_date date, p_registration_opens_at timestamptz, p_registration_closes_at timestamptz, p_schedule text, p_venue text, p_capacity integer, p_fee numeric, p_instalments_allowed boolean, p_minimum_initial_payment numeric, p_payment_deadline timestamptz, p_reservation_duration_hours integer) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid;  v_action text;
BEGIN
  PERFORM private.require_academy_permission('academy.cohorts.manage');
  PERFORM private.lock_academy_integrity();
  IF NOT EXISTS (SELECT 1 FROM public.courses WHERE id=p_course_id AND status<>'archived') THEN RAISE EXCEPTION 'Course unavailable.' USING ERRCODE='23514'; END IF;
  INSERT INTO public.course_cohorts (course_id, cohort_reference, name, delivery_mode, audience_type, start_date, end_date, registration_opens_at, registration_closes_at, schedule, venue, capacity, fee, instalments_allowed, minimum_initial_payment, payment_deadline, reservation_duration_hours, created_by) VALUES (p_course_id, p_cohort_reference, p_name, p_delivery_mode, p_audience_type, p_start_date, p_end_date, p_registration_opens_at, p_registration_closes_at, p_schedule, p_venue, p_capacity, p_fee, p_instalments_allowed, p_minimum_initial_payment, p_payment_deadline, p_reservation_duration_hours, auth.uid()) RETURNING id INTO v_id;
  PERFORM private.write_academy_audit_log('ACADEMY_COHORT_CREATED', 'course_cohort', v_id);

  RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.create_academy_cohort(uuid, text, text, text, text, date, date, timestamptz, timestamptz, text, text, integer, numeric, boolean, numeric, timestamptz, integer) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.create_academy_cohort(uuid, text, text, text, text, date, date, timestamptz, timestamptz, text, text, integer, numeric, boolean, numeric, timestamptz, integer) TO authenticated;

CREATE FUNCTION public.update_academy_cohort(p_id uuid, p_expected_updated_at timestamptz, p_name text, p_delivery_mode text, p_audience_type text, p_start_date date, p_end_date date, p_registration_opens_at timestamptz, p_registration_closes_at timestamptz, p_schedule text, p_venue text, p_capacity integer, p_fee numeric, p_instalments_allowed boolean, p_minimum_initial_payment numeric, p_payment_deadline timestamptz, p_reservation_duration_hours integer) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid; v_old public.course_cohorts%ROWTYPE; v_action text;
BEGIN
  PERFORM private.require_academy_permission('academy.cohorts.manage');
  PERFORM private.lock_academy_integrity();
  SELECT * INTO v_old FROM public.course_cohorts WHERE id=p_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Record not found.' USING ERRCODE='P0002'; END IF;
  IF p_expected_updated_at IS NULL OR v_old.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Record changed; reload before retrying.' USING ERRCODE='40001'; END IF;
  IF v_old.status IN ('completed','cancelled') THEN RAISE EXCEPTION 'Terminal cohort.' USING ERRCODE='23514'; END IF;
  UPDATE public.course_cohorts SET name=p_name, delivery_mode=p_delivery_mode, audience_type=p_audience_type, start_date=p_start_date, end_date=p_end_date, registration_opens_at=p_registration_opens_at, registration_closes_at=p_registration_closes_at, schedule=p_schedule, venue=p_venue, capacity=p_capacity, fee=p_fee, instalments_allowed=p_instalments_allowed, minimum_initial_payment=p_minimum_initial_payment, payment_deadline=p_payment_deadline, reservation_duration_hours=p_reservation_duration_hours WHERE id=p_id RETURNING id INTO v_id;
  PERFORM private.write_academy_audit_log('ACADEMY_COHORT_UPDATED', 'course_cohort', v_id);
  IF v_old.capacity IS DISTINCT FROM p_capacity THEN
  PERFORM private.write_academy_audit_log('ACADEMY_COHORT_CAPACITY_CHANGED', 'course_cohort', v_id);
  END IF;

  RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.update_academy_cohort(uuid, timestamptz, text, text, text, date, date, timestamptz, timestamptz, text, text, integer, numeric, boolean, numeric, timestamptz, integer) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.update_academy_cohort(uuid, timestamptz, text, text, text, date, date, timestamptz, timestamptz, text, text, integer, numeric, boolean, numeric, timestamptz, integer) TO authenticated;

CREATE FUNCTION public.set_academy_cohort_status(p_id uuid, p_expected_updated_at timestamptz, p_status text, p_cancellation_reason text) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid; v_old public.course_cohorts%ROWTYPE; v_action text;
BEGIN
  PERFORM private.require_academy_permission('academy.cohorts.manage');
  PERFORM private.lock_academy_integrity();
  SELECT * INTO v_old FROM public.course_cohorts WHERE id=p_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Record not found.' USING ERRCODE='P0002'; END IF;
  IF p_expected_updated_at IS NULL OR v_old.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Record changed; reload before retrying.' USING ERRCODE='40001'; END IF;
  IF p_status IS NULL OR p_status=v_old.status OR p_status NOT IN ('scheduled','registration_open','registration_closed','in_progress','completed','cancelled') THEN RAISE EXCEPTION 'Invalid cohort transition.' USING ERRCODE='23514'; END IF;
  IF p_status IN ('completed','cancelled') AND (EXISTS (SELECT 1 FROM public.course_enrollments WHERE cohort_id=p_id AND status IN ('pending_confirmation','confirmed','in_progress')) OR EXISTS (SELECT 1 FROM public.course_registrations WHERE cohort_id=p_id AND status IN ('pending','under_review'))) THEN RAISE EXCEPTION 'Resolve active enrolments and registrations first.' USING ERRCODE='23514'; END IF;
  IF p_status='registration_open' AND (v_old.registration_opens_at IS NULL OR v_old.registration_closes_at IS NULL OR v_old.registration_closes_at<=clock_timestamp()) THEN RAISE EXCEPTION 'Registration window is missing or expired.' USING ERRCODE='23514'; END IF;
  IF p_status<>'cancelled' AND p_cancellation_reason IS NOT NULL THEN RAISE EXCEPTION 'Cancellation reason is only valid for cancellation.' USING ERRCODE='22023'; END IF;
  UPDATE public.course_cohorts SET status=p_status, cancellation_reason=CASE WHEN p_status='cancelled' THEN p_cancellation_reason END, cancelled_at=CASE WHEN p_status='cancelled' THEN clock_timestamp() END, cancelled_by=CASE WHEN p_status='cancelled' THEN auth.uid() END WHERE id=p_id RETURNING id INTO v_id;
  v_action := CASE p_status WHEN 'scheduled' THEN 'ACADEMY_COHORT_SCHEDULED' WHEN 'registration_open' THEN 'ACADEMY_COHORT_REGISTRATION_OPENED' WHEN 'registration_closed' THEN 'ACADEMY_COHORT_REGISTRATION_CLOSED' WHEN 'in_progress' THEN 'ACADEMY_COHORT_STARTED' WHEN 'completed' THEN 'ACADEMY_COHORT_COMPLETED' ELSE 'ACADEMY_COHORT_CANCELLED' END;
  PERFORM private.write_academy_audit_log(v_action, 'course_cohort', v_id);

  RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.set_academy_cohort_status(uuid, timestamptz, text, text) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.set_academy_cohort_status(uuid, timestamptz, text, text) TO authenticated;

COMMIT;
