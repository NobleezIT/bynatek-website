BEGIN;
CREATE FUNCTION public.transition_service_delivery(p_id uuid, p_expected_updated_at timestamptz, p_status text, p_reason text) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE r public.service_requests%ROWTYPE;
BEGIN
PERFORM private.lock_service_integrity();
SELECT * INTO r FROM public.service_requests WHERE id=p_id FOR UPDATE;
IF NOT FOUND THEN RAISE EXCEPTION 'Record unavailable' USING ERRCODE='42501'; END IF;
PERFORM private.require_service_permission('services.delivery.manage',r.department);
IF p_expected_updated_at IS NULL OR r.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Reload changed record' USING ERRCODE='40001'; END IF;
IF NOT coalesce((r.status='accepted' AND p_status IN ('in_progress','on_hold')) OR (r.status='in_progress' AND p_status IN ('on_hold','completed')) OR (r.status='on_hold' AND p_status='in_progress') OR (r.status='completed' AND p_status='closed'),false) THEN RAISE EXCEPTION 'Invalid delivery transition'; END IF;
IF p_status IN ('on_hold','completed') AND nullif(btrim(p_reason),'') IS NULL THEN RAISE EXCEPTION 'Reason required'; END IF;
UPDATE public.service_requests SET status=p_status,status_reason=p_reason,completed_at=CASE WHEN p_status='completed' THEN clock_timestamp() ELSE completed_at END,closed_at=CASE WHEN p_status='closed' THEN clock_timestamp() ELSE closed_at END,closed_by=CASE WHEN p_status='closed' THEN auth.uid() ELSE closed_by END WHERE id=p_id;
INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details) VALUES(auth.uid(),'SERVICE_DELIVERY_TRANSITION','service_request',p_id,jsonb_build_object('module','services','from',r.status,'to',p_status));
RETURN p_id;
END; $$;
REVOKE ALL ON FUNCTION public.transition_service_delivery(uuid, timestamptz, text, text) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.transition_service_delivery(uuid, timestamptz, text, text) TO authenticated;

CREATE FUNCTION public.add_service_delivery_note(p_id uuid, p_expected_updated_at timestamptz, p_note text) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE r public.service_requests%ROWTYPE; v_id uuid;
BEGIN
PERFORM private.lock_service_integrity();
SELECT * INTO r FROM public.service_requests WHERE id=p_id FOR UPDATE;
IF NOT FOUND THEN RAISE EXCEPTION 'Record unavailable' USING ERRCODE='42501'; END IF;
PERFORM private.require_service_permission('services.delivery.manage',r.department);
IF p_expected_updated_at IS NULL OR r.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Reload changed record' USING ERRCODE='40001'; END IF;
IF r.status NOT IN ('accepted','in_progress','on_hold','completed') THEN RAISE EXCEPTION 'Delivery note unavailable'; END IF;
INSERT INTO public.service_request_notes(service_request_id,note_type,note,created_by) VALUES(p_id,'delivery_update',p_note,auth.uid()) RETURNING id INTO v_id;
INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details) VALUES(auth.uid(),'SERVICE_DELIVERY_NOTE_CREATED','service_request_note',v_id,jsonb_build_object('module','services'));
RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.add_service_delivery_note(uuid, timestamptz, text) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.add_service_delivery_note(uuid, timestamptz, text) TO authenticated;

COMMIT;
