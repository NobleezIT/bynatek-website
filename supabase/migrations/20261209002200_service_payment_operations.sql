BEGIN;
CREATE FUNCTION public.record_service_payment(p_submission_id uuid, p_customer_id uuid, p_department text, p_amount numeric, p_method text, p_transaction_reference text, p_date date, p_notes text) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid := gen_random_uuid();
BEGIN
PERFORM private.lock_service_integrity();
PERFORM private.require_service_permission('services.payments.record',p_department);
IF p_amount IS NULL OR p_amount <= 0 OR p_amount >= 'NaN'::numeric OR p_amount <> round(p_amount,2) THEN RAISE EXCEPTION 'Invalid amount'; END IF;
IF p_submission_id IS NULL THEN RAISE EXCEPTION 'Submission ID required'; END IF;
INSERT INTO public.service_payments(id,payment_reference,submission_id,customer_id,department,amount,payment_method,transaction_reference,payment_date,recording_notes,recorded_by) VALUES(v_id,'PAY-'||upper(v_id::text),p_submission_id,p_customer_id,p_department,p_amount,p_method,p_transaction_reference,p_date,p_notes,auth.uid());
INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details) VALUES(auth.uid(),'SERVICE_PAYMENT_RECORDED','service_payment',v_id,jsonb_build_object('module','services')); RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.record_service_payment(uuid, uuid, text, numeric, text, text, date, text) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.record_service_payment(uuid, uuid, text, numeric, text, text, date, text) TO authenticated;
CREATE FUNCTION public.verify_service_payment(p_id uuid, p_expected_updated_at timestamptz, p_decision text, p_notes text) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE r public.service_payments%ROWTYPE;
BEGIN
PERFORM private.lock_service_integrity();
SELECT * INTO r FROM public.service_payments WHERE id=p_id FOR UPDATE; IF NOT FOUND THEN RAISE EXCEPTION 'Record unavailable' USING ERRCODE='42501'; END IF;
PERFORM private.require_service_permission('services.payments.verify',r.department);
IF p_expected_updated_at IS NULL OR r.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Reload changed record' USING ERRCODE='40001'; END IF;
IF p_decision IS NULL OR p_decision NOT IN ('verified','rejected') OR nullif(btrim(p_notes),'') IS NULL THEN RAISE EXCEPTION 'Decision and justification required'; END IF;
UPDATE public.service_payments SET verification_status=p_decision,verified_by=auth.uid(),verified_at=clock_timestamp(),verification_notes=p_notes WHERE id=p_id;
INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details) VALUES(auth.uid(),'SERVICE_PAYMENT_VERIFICATION','service_payment',p_id,jsonb_build_object('module','services','decision',p_decision)); RETURN p_id;
END; $$;
REVOKE ALL ON FUNCTION public.verify_service_payment(uuid, timestamptz, text, text) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.verify_service_payment(uuid, timestamptz, text, text) TO authenticated;
CREATE FUNCTION public.allocate_service_payment(p_id uuid, p_quotation_id uuid, p_submission_id uuid, p_amount numeric, p_notes text) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE r public.service_payments%ROWTYPE; v_id uuid;
BEGIN
PERFORM private.lock_service_integrity();
SELECT * INTO r FROM public.service_payments WHERE id=p_id FOR UPDATE; IF NOT FOUND THEN RAISE EXCEPTION 'Record unavailable' USING ERRCODE='42501'; END IF;
PERFORM private.require_service_permission('services.payments.allocate',r.department);
IF p_amount IS NULL OR p_amount <= 0 OR p_amount >= 'NaN'::numeric OR p_amount <> round(p_amount,2) THEN RAISE EXCEPTION 'Invalid amount'; END IF;
IF p_submission_id IS NULL THEN RAISE EXCEPTION 'Submission ID required'; END IF;
INSERT INTO public.service_payment_allocations(payment_id,quotation_id,submission_id,allocated_amount,allocation_notes,allocated_by) VALUES(p_id,p_quotation_id,p_submission_id,p_amount,p_notes,auth.uid()) RETURNING id INTO v_id;
INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details) VALUES(auth.uid(),'SERVICE_PAYMENT_ALLOCATED','service_payment_allocation',v_id,jsonb_build_object('module','services')); RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.allocate_service_payment(uuid, uuid, uuid, numeric, text) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.allocate_service_payment(uuid, uuid, uuid, numeric, text) TO authenticated;
CREATE FUNCTION public.reverse_service_payment(p_id uuid, p_expected_updated_at timestamptz, p_submission_id uuid, p_amount numeric, p_date date, p_reason text, p_allocations jsonb) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE r public.service_payments%ROWTYPE; v_id uuid := gen_random_uuid(); a record; q record; v_allocation uuid;
BEGIN
PERFORM private.lock_service_integrity();
SELECT * INTO r FROM public.service_payments WHERE id=p_id FOR UPDATE; IF NOT FOUND THEN RAISE EXCEPTION 'Record unavailable' USING ERRCODE='42501'; END IF;
PERFORM private.require_service_permission('services.payments.reverse',r.department);
IF p_expected_updated_at IS NULL OR r.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Reload changed record' USING ERRCODE='40001'; END IF;
IF p_amount IS NULL OR p_amount <= 0 OR p_amount >= 'NaN'::numeric OR p_amount <> round(p_amount,2) THEN RAISE EXCEPTION 'Invalid amount'; END IF;
IF p_submission_id IS NULL OR nullif(btrim(p_reason),'') IS NULL OR p_allocations IS NULL OR jsonb_typeof(p_allocations) <> 'array' THEN RAISE EXCEPTION 'Reversal reason, submission ID and allocation array required'; END IF;
INSERT INTO public.service_payments(id,payment_reference,submission_id,customer_id,department,transaction_type,original_payment_id,amount,payment_method,payment_date,verification_status,reversal_reason,recorded_by,verified_by,verified_at,verification_notes) VALUES(v_id,'REV-'||upper(v_id::text),p_submission_id,r.customer_id,r.department,'reversal',p_id,p_amount,r.payment_method,p_date,'verified',p_reason,auth.uid(),auth.uid(),clock_timestamp(),p_reason);
FOR a IN SELECT * FROM jsonb_to_recordset(p_allocations) AS x(original_allocation_id uuid, amount numeric) LOOP
IF a.amount IS NULL OR a.amount <= 0 OR a.amount >= 'NaN'::numeric OR a.amount <> round(a.amount,2) THEN RAISE EXCEPTION 'Invalid reversal allocation amount'; END IF;
INSERT INTO public.service_payment_allocations(payment_id,quotation_id,allocation_type,original_allocation_id,allocated_amount,allocation_notes,allocated_by) SELECT v_id,o.quotation_id,'reversal',o.id,a.amount,p_reason,auth.uid() FROM public.service_payment_allocations o WHERE o.id=a.original_allocation_id AND o.payment_id=p_id RETURNING id INTO v_allocation;
IF NOT FOUND THEN RAISE EXCEPTION 'Invalid original allocation'; END IF;
INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details) VALUES(auth.uid(),'SERVICE_PAYMENT_ALLOCATION_REVERSED','service_payment_allocation',v_allocation,jsonb_build_object('module','services'));
END LOOP;
FOR q IN SELECT DISTINCT sr.id, sr.status, qt.id AS quotation_id, qt.required_initial_payment FROM public.service_payment_allocations al JOIN public.quotations qt ON qt.id=al.quotation_id JOIN public.service_requests sr ON sr.id=qt.service_request_id WHERE al.payment_id=v_id LOOP
IF q.status='in_progress' AND private.service_quotation_net_paid(q.quotation_id)<q.required_initial_payment THEN
UPDATE public.service_requests SET status='on_hold',status_reason='Payment reversal: initial payment shortfall' WHERE id=q.id;
INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details) VALUES(auth.uid(),'SERVICE_DELIVERY_PAYMENT_HOLD','service_request',q.id,jsonb_build_object('module','services'));
END IF;
END LOOP;
INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details) VALUES(auth.uid(),'SERVICE_PAYMENT_REVERSED','service_payment',v_id,jsonb_build_object('module','services','original_payment_id',p_id,'reason',p_reason)); RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.reverse_service_payment(uuid, timestamptz, uuid, numeric, date, text, jsonb) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.reverse_service_payment(uuid, timestamptz, uuid, numeric, date, text, jsonb) TO authenticated;
COMMIT;
