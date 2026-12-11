BEGIN;

CREATE TABLE private.service_payment_proofs (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    quotation_id uuid NOT NULL REFERENCES public.quotations(id) ON DELETE RESTRICT,
    token_hash text NOT NULL UNIQUE CHECK (token_hash ~ '^[0-9a-f]{64}$'),
    issued_by uuid NOT NULL REFERENCES public.staff_profiles(id) ON DELETE RESTRICT,
    issued_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    expires_at timestamptz NOT NULL,
    revoked_at timestamptz,
    uploaded_at timestamptz,
    media_type text CHECK (media_type IN ('image/png', 'image/jpeg')),
    content bytea CHECK (octet_length(content) BETWEEN 8 AND 1048576),
    CHECK (expires_at > issued_at),
    CHECK ((content IS NULL) = (uploaded_at IS NULL) AND (content IS NULL) = (media_type IS NULL)),
    CHECK (revoked_at IS NULL OR uploaded_at IS NULL)
);

CREATE INDEX service_payment_proofs_quotation_idx ON private.service_payment_proofs (quotation_id, issued_at DESC);
ALTER TABLE private.service_payment_proofs ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.service_payment_proofs FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;

CREATE FUNCTION public.issue_service_payment_proof_link(p_department text, p_quotation_id uuid, p_token_hash text)
RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
    proof_id uuid;
    quote public.quotations%ROWTYPE;
BEGIN
    PERFORM private.require_service_permission('services.payments.record', p_department);
    PERFORM private.lock_service_integrity();

    IF p_token_hash IS NULL OR p_token_hash !~ '^[0-9a-f]{64}$' THEN
        RAISE EXCEPTION 'Invalid link token' USING ERRCODE = '22023';
    END IF;
    SELECT q.* INTO quote FROM public.quotations q JOIN public.service_requests r ON r.id=q.service_request_id
    WHERE q.id=p_quotation_id AND r.department=p_department AND q.status='accepted';
    IF NOT FOUND OR private.service_quotation_net_paid(quote.id) >= quote.total_amount THEN
        RAISE EXCEPTION 'An accepted quotation with a balance is required' USING ERRCODE = '23514';
    END IF;

    UPDATE private.service_payment_proofs SET revoked_at=clock_timestamp()
    WHERE quotation_id=quote.id AND revoked_at IS NULL AND uploaded_at IS NULL;
    INSERT INTO private.service_payment_proofs (quotation_id, token_hash, issued_by, expires_at)
    VALUES (quote.id, p_token_hash, auth.uid(), clock_timestamp()+interval '7 days')
    RETURNING id INTO proof_id;

    INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details)
    VALUES(auth.uid(),'SERVICE_PAYMENT_PROOF_LINK_ISSUED','service_payment_proof',proof_id,
        jsonb_build_object('quotation_id',quote.id,'department',p_department));
    RETURN proof_id;
END;
$$;

CREATE FUNCTION public.submit_service_payment_proof(p_token_hash text, p_media_type text, p_content bytea)
RETURNS text
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
    proof private.service_payment_proofs%ROWTYPE;
    department text;
BEGIN
    IF session_user <> 'bynatek_enquiry_gateway' THEN
        RAISE EXCEPTION 'Denied' USING ERRCODE = '42501';
    END IF;
    IF p_token_hash IS NULL OR p_token_hash !~ '^[0-9a-f]{64}$'
        OR p_content IS NULL OR octet_length(p_content) NOT BETWEEN 8 AND 1048576
        OR NOT coalesce(
            (p_media_type='image/png' AND substring(p_content FROM 1 FOR 8)=decode('89504e470d0a1a0a','hex'))
            OR (p_media_type='image/jpeg' AND substring(p_content FROM 1 FOR 3)=decode('ffd8ff','hex')),
            false
        )
    THEN RAISE EXCEPTION 'Invalid image' USING ERRCODE = '22023'; END IF;

    PERFORM private.lock_service_integrity();
    SELECT * INTO proof FROM private.service_payment_proofs WHERE token_hash=p_token_hash FOR UPDATE;
    IF NOT FOUND OR proof.revoked_at IS NOT NULL OR proof.expires_at<=clock_timestamp() THEN
        RETURN 'unavailable';
    END IF;

    IF proof.uploaded_at IS NOT NULL THEN
        IF proof.content=p_content AND proof.media_type=p_media_type THEN RETURN 'accepted'; END IF;
        RETURN 'used';
    END IF;

    SELECT r.department INTO department FROM public.quotations q JOIN public.service_requests r ON r.id=q.service_request_id
    WHERE q.id=proof.quotation_id AND q.status='accepted' AND private.service_quotation_net_paid(q.id)<q.total_amount;
    IF NOT FOUND THEN RETURN 'unavailable'; END IF;

    UPDATE private.service_payment_proofs
    SET content=p_content, media_type=p_media_type, uploaded_at=clock_timestamp() WHERE id=proof.id;

    INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details)
    VALUES(NULL,'SERVICE_PAYMENT_PROOF_RECEIVED','service_payment_proof',proof.id,
        jsonb_build_object('quotation_id',proof.quotation_id,'department',department));
    RETURN 'accepted';
END;
$$;

CREATE FUNCTION public.list_service_payment_proofs(p_department text, p_quotation_ids uuid[])
RETURNS TABLE(id uuid, quotation_id uuid, uploaded_at timestamptz, media_type text)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
    PERFORM private.require_service_permission('services.finance.view', p_department);
    IF p_quotation_ids IS NULL OR cardinality(p_quotation_ids) NOT BETWEEN 1 AND 25 THEN
        RAISE EXCEPTION 'Invalid quotation list' USING ERRCODE = '22023';
    END IF;
    RETURN QUERY SELECT p.id,p.quotation_id,p.uploaded_at,p.media_type FROM private.service_payment_proofs p
    JOIN public.quotations q ON q.id=p.quotation_id JOIN public.service_requests r ON r.id=q.service_request_id
    WHERE q.id=ANY(p_quotation_ids) AND r.department=p_department AND p.uploaded_at IS NOT NULL
    ORDER BY p.uploaded_at DESC,p.id;
END;
$$;

CREATE FUNCTION public.download_service_payment_proof(p_department text, p_proof_id uuid)
RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
    proof private.service_payment_proofs%ROWTYPE;
BEGIN
    PERFORM private.require_service_permission('services.finance.view', p_department);
    SELECT p.* INTO proof FROM private.service_payment_proofs p
    JOIN public.quotations q ON q.id=p.quotation_id JOIN public.service_requests r ON r.id=q.service_request_id
    WHERE p.id=p_proof_id AND r.department=p_department AND p.uploaded_at IS NOT NULL;
    IF NOT FOUND THEN RAISE EXCEPTION 'Proof unavailable' USING ERRCODE = 'P0002'; END IF;

    INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details)
    VALUES(auth.uid(),'SERVICE_PAYMENT_PROOF_DOWNLOADED','service_payment_proof',proof.id,
        jsonb_build_object('quotation_id',proof.quotation_id,'department',p_department));
    RETURN jsonb_build_object('media_type',proof.media_type,'content',encode(proof.content,'base64'));
END;
$$;

REVOKE ALL ON FUNCTION public.issue_service_payment_proof_link(text,uuid,text),
    public.submit_service_payment_proof(text,text,bytea), public.list_service_payment_proofs(text,uuid[]),
    public.download_service_payment_proof(text,uuid)
FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;

GRANT EXECUTE ON FUNCTION public.issue_service_payment_proof_link(text,uuid,text),
    public.list_service_payment_proofs(text,uuid[]), public.download_service_payment_proof(text,uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.submit_service_payment_proof(text,text,bytea) TO bynatek_enquiry_gateway;

COMMIT;
