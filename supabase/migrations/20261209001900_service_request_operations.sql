BEGIN;

CREATE FUNCTION public.create_service_request(p_department text, p_service_id uuid, p_submitted_customer_type text, p_submitted_full_name text, p_submitted_organisation_name text, p_submitted_email text, p_submitted_phone text, p_description text, p_request_details jsonb, p_delivery_mode text, p_delivery_state text, p_delivery_city text, p_preferred_date date, p_estimated_budget numeric, p_privacy_notice_version text, p_privacy_acknowledged_at timestamptz) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid; v_service public.service_catalog%ROWTYPE;
BEGIN
PERFORM private.require_service_permission('services.requests.manage',p_department);
PERFORM private.lock_service_integrity();
SELECT * INTO v_service FROM public.service_catalog WHERE id=p_service_id AND department=p_department AND status='published' AND EXISTS(SELECT 1 FROM public.service_categories WHERE id=category_id AND is_active);
IF NOT FOUND THEN RAISE EXCEPTION 'Service unavailable' USING ERRCODE='23514'; END IF;
IF p_delivery_mode IS NULL OR NOT (p_delivery_mode=ANY(v_service.delivery_modes) OR (p_delivery_mode='either' AND cardinality(v_service.delivery_modes)=2)) THEN RAISE EXCEPTION 'Delivery mode unavailable' USING ERRCODE='23514'; END IF;
IF p_privacy_acknowledged_at IS NULL OR p_privacy_acknowledged_at>clock_timestamp() THEN RAISE EXCEPTION 'Invalid acknowledgement' USING ERRCODE='23514'; END IF;
INSERT INTO public.service_requests(request_reference,department,service_id,form_template,form_version,source,created_by,submitted_customer_type,submitted_full_name,submitted_organisation_name,submitted_email,submitted_phone,description,request_details,delivery_mode,delivery_state,delivery_city,preferred_date,estimated_budget,privacy_notice_version,privacy_acknowledged_at) VALUES('SR-'||upper(replace(gen_random_uuid()::text,'-','')),p_department,p_service_id,v_service.form_template,v_service.form_version,'staff_manual',auth.uid(),p_submitted_customer_type,p_submitted_full_name,p_submitted_organisation_name,p_submitted_email,p_submitted_phone,p_description,p_request_details,p_delivery_mode,p_delivery_state,p_delivery_city,p_preferred_date,p_estimated_budget,p_privacy_notice_version,p_privacy_acknowledged_at) RETURNING id INTO v_id;
INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details) VALUES(auth.uid(),'SERVICE_REQUEST_CREATED','service_request',v_id,jsonb_build_object('module','services'));
RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.create_service_request(text, uuid, text, text, text, text, text, text, jsonb, text, text, text, date, numeric, text, timestamptz) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.create_service_request(text, uuid, text, text, text, text, text, text, jsonb, text, text, text, date, numeric, text, timestamptz) TO authenticated;

CREATE FUNCTION public.review_service_request(p_id uuid, p_expected_updated_at timestamptz, p_status text, p_reason text) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid; v_old public.service_requests%ROWTYPE;
BEGIN
PERFORM private.lock_service_integrity();
SELECT * INTO v_old FROM public.service_requests WHERE id=p_id FOR UPDATE;
IF NOT FOUND THEN RAISE EXCEPTION 'Record unavailable' USING ERRCODE='42501'; END IF;
PERFORM private.require_service_permission('services.requests.manage',v_old.department);
IF p_expected_updated_at IS NULL OR v_old.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Reload changed record' USING ERRCODE='40001'; END IF;
IF v_old.status NOT IN ('submitted','under_review','awaiting_customer','quotation_pending','rejected','cancelled') OR p_status IS NULL OR p_status NOT IN ('under_review','awaiting_customer','quotation_pending','rejected','cancelled') OR p_status=v_old.status THEN RAISE EXCEPTION 'Invalid review transition' USING ERRCODE='23514'; END IF;
IF v_old.status IN ('rejected','cancelled') THEN PERFORM private.require_service_permission('services.requests.reopen',v_old.department); END IF;
UPDATE public.service_requests SET status=p_status,status_reason=p_reason,reviewed_by=auth.uid(),reviewed_at=clock_timestamp() WHERE id=p_id RETURNING id INTO v_id;
INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details) VALUES(auth.uid(),'SERVICE_REQUEST_REVIEWED','service_request',v_id,jsonb_build_object('module','services'));
RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.review_service_request(uuid, timestamptz, text, text) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.review_service_request(uuid, timestamptz, text, text) TO authenticated;

CREATE FUNCTION public.link_service_request_customer(p_id uuid, p_expected_updated_at timestamptz, p_customer_id uuid) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid; v_old public.service_requests%ROWTYPE;
BEGIN
PERFORM private.lock_service_integrity();
SELECT * INTO v_old FROM public.service_requests WHERE id=p_id FOR UPDATE;
IF NOT FOUND THEN RAISE EXCEPTION 'Record unavailable' USING ERRCODE='42501'; END IF;
PERFORM private.require_service_permission('services.requests.manage',v_old.department);
IF p_expected_updated_at IS NULL OR v_old.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Reload changed record' USING ERRCODE='40001'; END IF;
IF v_old.status NOT IN ('under_review','awaiting_customer','quotation_pending') OR NOT private.service_customer_is_eligible(p_customer_id,v_old.department) THEN RAISE EXCEPTION 'Customer linkage unavailable' USING ERRCODE='23514'; END IF;
IF v_old.customer_registration_request_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.customer_registration_requests WHERE id=v_old.customer_registration_request_id AND status='approved' AND customer_id=p_customer_id AND department=v_old.department) THEN RAISE EXCEPTION 'Registration approval required' USING ERRCODE='23514'; END IF;
UPDATE public.service_requests SET customer_id=p_customer_id WHERE id=p_id RETURNING id INTO v_id;
INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details) VALUES(auth.uid(),'SERVICE_REQUEST_CUSTOMER_LINKED','service_request',v_id,jsonb_build_object('module','services'));
RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.link_service_request_customer(uuid, timestamptz, uuid) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.link_service_request_customer(uuid, timestamptz, uuid) TO authenticated;

CREATE FUNCTION public.register_service_request_customer(p_id uuid, p_expected_updated_at timestamptz) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid; v_old public.service_requests%ROWTYPE; v_registration uuid;
BEGIN
PERFORM private.lock_service_integrity();
SELECT * INTO v_old FROM public.service_requests WHERE id=p_id FOR UPDATE;
IF NOT FOUND THEN RAISE EXCEPTION 'Record unavailable' USING ERRCODE='42501'; END IF;
PERFORM private.require_service_permission('services.requests.manage',v_old.department);
IF p_expected_updated_at IS NULL OR v_old.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Reload changed record' USING ERRCODE='40001'; END IF;
IF v_old.status NOT IN ('under_review','awaiting_customer') OR v_old.customer_id IS NOT NULL OR v_old.customer_registration_request_id IS NOT NULL THEN RAISE EXCEPTION 'Registration unavailable' USING ERRCODE='23514'; END IF;
v_registration:=public.submit_customer_registration(v_old.submitted_customer_type,v_old.submitted_full_name,v_old.department,v_old.department,v_old.submitted_organisation_name,v_old.submitted_email,v_old.submitted_phone,NULL,NULL,NULL);
UPDATE public.service_requests SET customer_registration_request_id=v_registration WHERE id=p_id RETURNING id INTO v_id;
INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details) VALUES(auth.uid(),'SERVICE_REQUEST_REGISTRATION_LINKED','service_request',v_id,jsonb_build_object('module','services'));
RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.register_service_request_customer(uuid, timestamptz) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.register_service_request_customer(uuid, timestamptz) TO authenticated;

CREATE FUNCTION public.add_service_request_note(p_id uuid, p_expected_updated_at timestamptz, p_note_type text, p_note text) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid; v_old public.service_requests%ROWTYPE;
BEGIN
PERFORM private.lock_service_integrity();
SELECT * INTO v_old FROM public.service_requests WHERE id=p_id FOR UPDATE;
IF NOT FOUND THEN RAISE EXCEPTION 'Record unavailable' USING ERRCODE='42501'; END IF;
PERFORM private.require_service_permission('services.requests.manage',v_old.department);
IF p_expected_updated_at IS NULL OR v_old.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Reload changed record' USING ERRCODE='40001'; END IF;
IF p_note_type IS NULL OR p_note_type NOT IN ('general','assessment','customer_communication') THEN RAISE EXCEPTION 'Invalid review note type' USING ERRCODE='23514'; END IF;
INSERT INTO public.service_request_notes(service_request_id,note_type,note,created_by) VALUES(p_id,p_note_type,p_note,auth.uid()) RETURNING id INTO v_id;
INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details) VALUES(auth.uid(),'SERVICE_REQUEST_NOTE_CREATED','service_request_note',v_id,jsonb_build_object('module','services'));
RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.add_service_request_note(uuid, timestamptz, text, text) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.add_service_request_note(uuid, timestamptz, text, text) TO authenticated;

COMMIT;
