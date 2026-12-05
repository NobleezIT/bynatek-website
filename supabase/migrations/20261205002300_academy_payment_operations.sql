BEGIN;

CREATE FUNCTION public.record_academy_payment(p_submission_id uuid,p_customer_id uuid,p_amount numeric,p_method text,p_transaction_reference text,p_payment_date date,p_notes text) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid := gen_random_uuid();
BEGIN
 PERFORM private.require_academy_permission('academy.payments.record');
 PERFORM private.lock_academy_integrity();
 IF p_amount IS NULL OR p_amount <= 0 OR p_amount >= 1000000000000 OR p_amount <> round(p_amount,2) THEN RAISE EXCEPTION 'Invalid amount.' USING ERRCODE='22023'; END IF;
 IF p_submission_id IS NULL OR p_payment_date IS NULL OR p_payment_date > current_date THEN RAISE EXCEPTION 'Invalid submission or payment date.' USING ERRCODE='22023'; END IF;
 PERFORM private.require_academy_customer(p_customer_id);
 INSERT INTO public.academy_payments(id,payment_reference,submission_id,customer_id,amount,payment_method,transaction_reference,payment_date,recording_notes,recorded_by)
 VALUES(v_id,'PAY-'||upper(replace(v_id::text,'-','')),p_submission_id,p_customer_id,p_amount,p_method,nullif(btrim(p_transaction_reference),''),p_payment_date,nullif(btrim(p_notes),''),auth.uid());
 PERFORM private.write_academy_audit_log('ACADEMY_PAYMENT_RECORDED','academy_payment',v_id);
 RETURN v_id;
END;
$$;
REVOKE ALL ON FUNCTION public.record_academy_payment(uuid,uuid,numeric,text,text,date,text) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.record_academy_payment(uuid,uuid,numeric,text,text,date,text) TO authenticated;

CREATE FUNCTION public.verify_academy_payment(p_id uuid,p_expected_updated_at timestamptz,p_status text,p_notes text) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE r public.academy_payments%ROWTYPE;
BEGIN
 PERFORM private.require_academy_permission('academy.payments.verify');
 PERFORM private.lock_academy_integrity();
 SELECT * INTO STRICT r FROM public.academy_payments WHERE id=p_id FOR UPDATE;
 IF p_expected_updated_at IS NULL OR r.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Record changed; reload.' USING ERRCODE='40001'; END IF;
 IF r.transaction_type <> 'payment' OR r.verification_status <> 'pending_verification' OR p_status IS NULL OR p_status NOT IN ('verified','rejected') OR nullif(btrim(p_notes),'') IS NULL THEN RAISE EXCEPTION 'Invalid verification decision.' USING ERRCODE='22023'; END IF;
 UPDATE public.academy_payments SET verification_status=p_status,verified_by=auth.uid(),verified_at=clock_timestamp(),verification_notes=btrim(p_notes) WHERE id=p_id;
 PERFORM private.write_academy_audit_log(CASE WHEN p_status='verified' THEN 'ACADEMY_PAYMENT_VERIFIED' ELSE 'ACADEMY_PAYMENT_REJECTED' END,'academy_payment',p_id);
 RETURN p_id;
END;
$$;
REVOKE ALL ON FUNCTION public.verify_academy_payment(uuid,timestamptz,text,text) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.verify_academy_payment(uuid,timestamptz,text,text) TO authenticated;

CREATE FUNCTION public.allocate_academy_payment(p_submission_id uuid,p_payment_id uuid,p_enrollment_id uuid,p_amount numeric,p_notes text) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid := gen_random_uuid();
BEGIN
 PERFORM private.require_academy_permission('academy.payments.verify');
 PERFORM private.lock_academy_integrity();
 IF p_amount IS NULL OR p_amount <= 0 OR p_amount >= 1000000000000 OR p_amount <> round(p_amount,2) THEN RAISE EXCEPTION 'Invalid amount.' USING ERRCODE='22023'; END IF;
 IF p_submission_id IS NULL THEN RAISE EXCEPTION 'Submission ID required.' USING ERRCODE='22023'; END IF;
 INSERT INTO public.academy_payment_allocations(id,submission_id,payment_id,enrollment_id,allocated_amount,allocation_notes,allocated_by)
 VALUES(v_id,p_submission_id,p_payment_id,p_enrollment_id,p_amount,nullif(btrim(p_notes),''),auth.uid());
 PERFORM private.write_academy_audit_log('ACADEMY_PAYMENT_ALLOCATED','academy_payment_allocation',v_id);
 RETURN v_id;
END;
$$;
REVOKE ALL ON FUNCTION public.allocate_academy_payment(uuid,uuid,uuid,numeric,text) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.allocate_academy_payment(uuid,uuid,uuid,numeric,text) TO authenticated;

CREATE FUNCTION public.reverse_academy_payment(p_submission_id uuid,p_payment_id uuid,p_amount numeric,p_reason text,p_allocations jsonb) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE r public.academy_payments%ROWTYPE; a public.academy_payment_allocations%ROWTYPE; item jsonb; v_id uuid := gen_random_uuid(); v_alloc uuid; v_amount numeric;
BEGIN
 PERFORM private.require_academy_super_admin();
 PERFORM private.lock_academy_integrity();
 IF p_amount IS NULL OR p_amount <= 0 OR p_amount >= 1000000000000 OR p_amount <> round(p_amount,2) THEN RAISE EXCEPTION 'Invalid amount.' USING ERRCODE='22023'; END IF;
 IF p_submission_id IS NULL OR nullif(btrim(p_reason),'') IS NULL OR p_allocations IS NULL OR jsonb_typeof(p_allocations) <> 'array' THEN RAISE EXCEPTION 'Invalid reversal request.' USING ERRCODE='22023'; END IF;
 SELECT * INTO STRICT r FROM public.academy_payments WHERE id=p_payment_id FOR UPDATE;
 INSERT INTO public.academy_payments(id,payment_reference,submission_id,customer_id,transaction_type,original_payment_id,amount,payment_method,payment_date,verification_status,reversal_reason,recorded_by,verified_by,verified_at,verification_notes)
 VALUES(v_id,'REV-'||upper(replace(v_id::text,'-','')),p_submission_id,r.customer_id,'reversal',r.id,p_amount,r.payment_method,current_date,'verified',btrim(p_reason),auth.uid(),auth.uid(),clock_timestamp(),btrim(p_reason));
 FOR item IN SELECT value FROM jsonb_array_elements(p_allocations) LOOP
   SELECT * INTO STRICT a FROM public.academy_payment_allocations WHERE id=(item->>'allocation_id')::uuid;
   v_amount := (item->>'amount')::numeric;
   IF v_amount IS NULL OR v_amount <= 0 OR v_amount >= 1000000000000 OR v_amount <> round(v_amount,2) THEN RAISE EXCEPTION 'Invalid allocation reversal amount.' USING ERRCODE='22023'; END IF;
   v_alloc := gen_random_uuid();
   INSERT INTO public.academy_payment_allocations(id,payment_id,enrollment_id,allocation_type,original_allocation_id,allocated_amount,allocation_notes,allocated_by)
   VALUES(v_alloc,v_id,a.enrollment_id,'reversal',a.id,v_amount,btrim(p_reason),auth.uid());
   PERFORM private.write_academy_audit_log('ACADEMY_ALLOCATION_REVERSED','academy_payment_allocation',v_alloc);
 END LOOP;
 IF private.academy_net_allocated(r.id) > private.academy_net_payment(r.id) THEN RAISE EXCEPTION 'Allocation reversals insufficient.' USING ERRCODE='23514'; END IF;
 PERFORM private.write_academy_audit_log('ACADEMY_PAYMENT_REVERSED','academy_payment',v_id);
 RETURN v_id;
END;
$$;
REVOKE ALL ON FUNCTION public.reverse_academy_payment(uuid,uuid,numeric,text,jsonb) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.reverse_academy_payment(uuid,uuid,numeric,text,jsonb) TO authenticated;

CREATE FUNCTION public.get_academy_payment_balance(p_id uuid) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE r public.academy_payments%ROWTYPE; n numeric; a numeric;
BEGIN
 PERFORM private.require_academy_permission('academy.payments.view');
 SELECT * INTO STRICT r FROM public.academy_payments WHERE id=p_id AND transaction_type='payment';
 n := private.academy_net_payment(r.id); a := private.academy_net_allocated(r.id);
 RETURN jsonb_build_object('payment_id',r.id,'verification_status',r.verification_status,'net_payment',n::text,'net_allocated',a::text,'available_balance',(n-a)::text);
END;
$$;
REVOKE ALL ON FUNCTION public.get_academy_payment_balance(uuid) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.get_academy_payment_balance(uuid) TO authenticated;

CREATE FUNCTION public.get_academy_enrollment_financial_summary(p_id uuid) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE r public.course_enrollments%ROWTYPE; n numeric;
BEGIN
 PERFORM private.require_academy_permission('academy.enrollments.view');
 SELECT * INTO STRICT r FROM public.course_enrollments WHERE id=p_id;
 n := private.academy_enrollment_net_paid(r.id);
 RETURN jsonb_build_object('enrollment_id',r.id,'agreed_fee',r.agreed_fee::text,'net_paid',n::text,'outstanding_balance',greatest(r.agreed_fee-n,0)::text,'required_initial_payment',r.required_initial_payment::text,'initial_payment_shortfall',greatest(r.required_initial_payment-n,0)::text);
END;
$$;
REVOKE ALL ON FUNCTION public.get_academy_enrollment_financial_summary(uuid) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.get_academy_enrollment_financial_summary(uuid) TO authenticated;

COMMIT;
