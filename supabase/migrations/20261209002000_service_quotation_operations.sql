BEGIN;
CREATE FUNCTION public.create_service_quotation(p_id uuid, p_expected_updated_at timestamptz, p_scope text, p_timeframe text, p_terms text, p_payment_terms text, p_valid_until timestamptz) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE r public.service_requests%ROWTYPE; prev public.quotations%ROWTYPE; v_id uuid;
BEGIN
PERFORM private.lock_service_integrity();
SELECT * INTO r FROM public.service_requests WHERE id=p_id FOR UPDATE;
IF NOT FOUND THEN RAISE EXCEPTION 'Record unavailable' USING ERRCODE='42501'; END IF;
PERFORM private.require_service_permission('services.quotations.manage',r.department);
IF p_expected_updated_at IS NULL OR r.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Reload changed record' USING ERRCODE='40001'; END IF;
SELECT * INTO prev FROM public.quotations WHERE service_request_id=p_id ORDER BY revision_number DESC LIMIT 1;
IF prev.status IN ('draft','accepted') THEN RAISE EXCEPTION 'Resolve current quotation first' USING ERRCODE='23514'; END IF;
IF p_valid_until IS NULL OR p_valid_until <= clock_timestamp() THEN RAISE EXCEPTION 'Invalid validity'; END IF;
INSERT INTO public.quotations(quotation_reference,service_request_id,revision_number,previous_quotation_id,scope_of_work,delivery_timeframe,terms,payment_terms,valid_until,created_by)
VALUES('QT-'||upper(gen_random_uuid()::text),p_id,coalesce(prev.revision_number,0)+1,prev.id,p_scope,p_timeframe,p_terms,p_payment_terms,p_valid_until,auth.uid()) RETURNING id INTO v_id;
UPDATE public.service_requests SET updated_at=clock_timestamp() WHERE id=p_id;
INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details) VALUES(auth.uid(),'SERVICE_QUOTATION_CREATED','quotation',v_id,jsonb_build_object('module','services'));
RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.create_service_quotation(uuid, timestamptz, text, text, text, text, timestamptz) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.create_service_quotation(uuid, timestamptz, text, text, text, text, timestamptz) TO authenticated;

CREATE FUNCTION public.save_service_quotation_draft(p_id uuid, p_expected_updated_at timestamptz, p_scope text, p_timeframe text, p_terms text, p_payment_terms text, p_valid_until timestamptz, p_items jsonb, p_discount numeric, p_tax numeric, p_initial numeric) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE r public.service_requests%ROWTYPE; q public.quotations%ROWTYPE; item jsonb; n integer:=0; qty numeric; price numeric;
BEGIN
PERFORM private.lock_service_integrity();
SELECT * INTO q FROM public.quotations WHERE id=p_id FOR UPDATE;
IF NOT FOUND THEN RAISE EXCEPTION 'Record unavailable' USING ERRCODE='42501'; END IF;
SELECT * INTO STRICT r FROM public.service_requests WHERE id=q.service_request_id FOR UPDATE;
PERFORM private.require_service_permission('services.quotations.manage',r.department);
IF p_expected_updated_at IS NULL OR q.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Reload changed record' USING ERRCODE='40001'; END IF;
IF q.status <> 'draft' OR r.status NOT IN ('quotation_pending','quoted') THEN RAISE EXCEPTION 'Draft unavailable'; END IF;
IF p_valid_until IS NULL OR p_valid_until <= clock_timestamp() OR jsonb_typeof(p_items) IS DISTINCT FROM 'array' THEN RAISE EXCEPTION 'Invalid draft input'; END IF;
IF jsonb_array_length(p_items) NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'Expected 1 to 100 items'; END IF;
IF p_discount IS NULL OR p_tax IS NULL OR p_initial IS NULL OR p_discount<>round(p_discount,2) OR p_tax<>round(p_tax,2) OR p_initial<>round(p_initial,2) THEN RAISE EXCEPTION 'Invalid monetary precision'; END IF;
DELETE FROM public.quotation_items WHERE quotation_id=p_id;
FOR item IN SELECT value FROM jsonb_array_elements(p_items) LOOP
IF jsonb_typeof(item) IS DISTINCT FROM 'object' OR jsonb_typeof(item->'quantity') IS DISTINCT FROM 'number' OR jsonb_typeof(item->'unit_price') IS DISTINCT FROM 'number' THEN RAISE EXCEPTION 'Invalid item'; END IF;
qty:=(item->>'quantity')::numeric; price:=(item->>'unit_price')::numeric;
IF qty<>round(qty,3) OR price<>round(price,2) THEN RAISE EXCEPTION 'Invalid item precision'; END IF;
INSERT INTO public.quotation_items(quotation_id,description,quantity,unit_price,display_order) VALUES(p_id,item->>'description',qty,price,n); n:=n+1;
END LOOP;
UPDATE public.quotations SET scope_of_work=p_scope,delivery_timeframe=p_timeframe,terms=p_terms,payment_terms=p_payment_terms,valid_until=p_valid_until,subtotal=private.service_quotation_item_subtotal(p_id),discount_amount=p_discount,tax_amount=p_tax,required_initial_payment=p_initial WHERE id=p_id;
INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details) VALUES(auth.uid(),'SERVICE_QUOTATION_DRAFT_SAVED','quotation',p_id,jsonb_build_object('module','services'));
RETURN p_id;
END; $$;
REVOKE ALL ON FUNCTION public.save_service_quotation_draft(uuid, timestamptz, text, text, text, text, timestamptz, jsonb, numeric, numeric, numeric) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.save_service_quotation_draft(uuid, timestamptz, text, text, text, text, timestamptz, jsonb, numeric, numeric, numeric) TO authenticated;

CREATE FUNCTION public.issue_service_quotation(p_id uuid, p_expected_updated_at timestamptz) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE r public.service_requests%ROWTYPE; q public.quotations%ROWTYPE; old_issue uuid;
BEGIN
PERFORM private.lock_service_integrity();
SELECT * INTO q FROM public.quotations WHERE id=p_id FOR UPDATE;
IF NOT FOUND THEN RAISE EXCEPTION 'Record unavailable' USING ERRCODE='42501'; END IF;
SELECT * INTO STRICT r FROM public.service_requests WHERE id=q.service_request_id FOR UPDATE;
PERFORM private.require_service_permission('services.quotations.manage',r.department);
IF p_expected_updated_at IS NULL OR q.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Reload changed record' USING ERRCODE='40001'; END IF;
IF q.status <> 'draft' THEN RAISE EXCEPTION 'Draft required'; END IF;
SELECT id INTO old_issue FROM public.quotations WHERE service_request_id=r.id AND status='issued';
IF old_issue IS NOT NULL THEN
UPDATE public.quotations SET status='superseded',status_reason='Replaced by revision '||q.revision_number WHERE id=old_issue;
INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details) VALUES(auth.uid(),'SERVICE_QUOTATION_SUPERSEDED','quotation',old_issue,jsonb_build_object('module','services'));
END IF;
UPDATE public.quotations SET status='issued',issued_by=auth.uid(),issued_at=clock_timestamp() WHERE id=p_id;
UPDATE public.service_requests SET status='quoted',status_reason=NULL WHERE id=r.id;
INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details) VALUES(auth.uid(),'SERVICE_QUOTATION_ISSUED','quotation',p_id,jsonb_build_object('module','services'));
RETURN p_id;
END; $$;
REVOKE ALL ON FUNCTION public.issue_service_quotation(uuid, timestamptz) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.issue_service_quotation(uuid, timestamptz) TO authenticated;

CREATE FUNCTION public.resolve_service_quotation(p_id uuid, p_expected_updated_at timestamptz, p_status text, p_reason text, p_method text, p_evidence text) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE r public.service_requests%ROWTYPE; q public.quotations%ROWTYPE;
BEGIN
PERFORM private.lock_service_integrity();
SELECT * INTO q FROM public.quotations WHERE id=p_id FOR UPDATE;
IF NOT FOUND THEN RAISE EXCEPTION 'Record unavailable' USING ERRCODE='42501'; END IF;
SELECT * INTO STRICT r FROM public.service_requests WHERE id=q.service_request_id FOR UPDATE;
PERFORM private.require_service_permission('services.quotations.manage',r.department);
IF p_expected_updated_at IS NULL OR q.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Reload changed record' USING ERRCODE='40001'; END IF;
IF p_status IS NULL OR p_status NOT IN ('accepted','declined','expired','withdrawn') OR q.status NOT IN ('draft','issued') THEN RAISE EXCEPTION 'Invalid resolution'; END IF;
IF q.status='draft' AND p_status<>'withdrawn' THEN RAISE EXCEPTION 'Draft may only be withdrawn'; END IF;
IF p_status='accepted' THEN
UPDATE public.quotations SET status='accepted',accepted_by=auth.uid(),accepted_at=clock_timestamp(),acceptance_method=p_method,acceptance_evidence=p_evidence,status_reason=NULL WHERE id=p_id;
UPDATE public.service_requests SET status='accepted',status_reason=NULL WHERE id=r.id;
ELSE
IF p_method IS NOT NULL OR p_evidence IS NOT NULL THEN RAISE EXCEPTION 'Unexpected acceptance data'; END IF;
UPDATE public.quotations SET status=p_status,status_reason=p_reason WHERE id=p_id;
IF q.status='issued' THEN UPDATE public.service_requests SET status='quotation_pending',status_reason=p_reason WHERE id=r.id; END IF;
END IF;
INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details) VALUES(auth.uid(),'SERVICE_QUOTATION_RESOLVED','quotation',p_id,jsonb_build_object('module','services','status',p_status));
RETURN p_id;
END; $$;
REVOKE ALL ON FUNCTION public.resolve_service_quotation(uuid, timestamptz, text, text, text, text) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.resolve_service_quotation(uuid, timestamptz, text, text, text, text) TO authenticated;

COMMIT;
