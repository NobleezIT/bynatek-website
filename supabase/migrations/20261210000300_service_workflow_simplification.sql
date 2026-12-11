BEGIN;

-- The combined operations can update a row more than once per transaction.
-- Advance versions on every write so a stale form can never issue a second revision.
CREATE FUNCTION private.advance_service_updated_at()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
    NEW.updated_at := greatest(clock_timestamp(), OLD.updated_at + interval '1 microsecond');
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.advance_service_updated_at()
FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;

DROP TRIGGER service_requests_updated_at ON public.service_requests;
CREATE TRIGGER service_requests_updated_at BEFORE UPDATE ON public.service_requests
FOR EACH ROW EXECUTE FUNCTION private.advance_service_updated_at();

DROP TRIGGER quotations_updated_at ON public.quotations;
CREATE TRIGGER quotations_updated_at BEFORE UPDATE ON public.quotations
FOR EACH ROW EXECUTE FUNCTION private.advance_service_updated_at();

DROP TRIGGER service_payments_updated_at ON public.service_payments;
CREATE TRIGGER service_payments_updated_at BEFORE UPDATE ON public.service_payments
FOR EACH ROW EXECUTE FUNCTION private.advance_service_updated_at();

CREATE FUNCTION public.prepare_and_issue_service_quotation(
    p_id uuid,
    p_expected_updated_at timestamptz,
    p_draft_id uuid,
    p_draft_updated_at timestamptz,
    p_scope text,
    p_timeframe text,
    p_terms text,
    p_payment_terms text,
    p_valid_until timestamptz,
    p_items jsonb,
    p_discount numeric,
    p_tax numeric,
    p_initial numeric
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    request public.service_requests%ROWTYPE;
    draft public.quotations%ROWTYPE;
    quotation_id uuid;
    quotation_version timestamptz;
BEGIN
    PERFORM private.lock_service_integrity();
    SELECT * INTO request FROM public.service_requests WHERE id = p_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Record unavailable' USING ERRCODE = '42501';
    END IF;
    PERFORM private.require_service_permission('services.quotations.manage', request.department);
    IF p_expected_updated_at IS NULL OR request.updated_at IS DISTINCT FROM p_expected_updated_at THEN
        RAISE EXCEPTION 'Request changed; reload' USING ERRCODE = '40001';
    END IF;
    IF request.status NOT IN ('quotation_pending', 'quoted') THEN
        RAISE EXCEPTION 'Request is unavailable for quotation' USING ERRCODE = '23514';
    END IF;

    IF p_draft_id IS NULL THEN
        quotation_id := public.create_service_quotation(
            request.id, request.updated_at, p_scope, p_timeframe, p_terms, p_payment_terms, p_valid_until
        );
        SELECT updated_at INTO STRICT quotation_version FROM public.quotations WHERE id = quotation_id;
    ELSE
        SELECT * INTO draft FROM public.quotations
        WHERE id = p_draft_id AND service_request_id = request.id AND status = 'draft'
        FOR UPDATE;
        IF NOT FOUND OR p_draft_updated_at IS NULL OR draft.updated_at IS DISTINCT FROM p_draft_updated_at THEN
            RAISE EXCEPTION 'Draft changed; reload' USING ERRCODE = '40001';
        END IF;
        quotation_id := draft.id;
        quotation_version := draft.updated_at;
    END IF;

    PERFORM public.save_service_quotation_draft(
        quotation_id, quotation_version, p_scope, p_timeframe, p_terms, p_payment_terms,
        p_valid_until, p_items, p_discount, p_tax, p_initial
    );
    SELECT updated_at INTO STRICT quotation_version FROM public.quotations WHERE id = quotation_id;
    RETURN public.issue_service_quotation(quotation_id, quotation_version);
END;
$$;

CREATE FUNCTION public.confirm_and_allocate_service_payment(
    p_id uuid,
    p_expected_updated_at timestamptz,
    p_submission_id uuid,
    p_quotation_id uuid,
    p_amount numeric,
    p_notes text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    payment public.service_payments%ROWTYPE;
    allocation public.service_payment_allocations%ROWTYPE;
    notes text := nullif(btrim(p_notes), '');
BEGIN
    IF private.is_super_admin() IS NOT TRUE THEN
        RAISE EXCEPTION 'Combined payment confirmation requires a Super Administrator' USING ERRCODE = '42501';
    END IF;
    PERFORM private.lock_service_integrity();
    IF p_submission_id IS NULL OR p_quotation_id IS NULL OR p_amount IS NULL OR p_amount <= 0
        OR p_amount >= 'Infinity'::numeric OR p_amount <> round(p_amount, 2) OR notes IS NULL
    THEN
        RAISE EXCEPTION 'Invalid payment confirmation details' USING ERRCODE = '22023';
    END IF;

    SELECT * INTO payment FROM public.service_payments WHERE id = p_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Record unavailable' USING ERRCODE = '42501';
    END IF;
    SELECT * INTO allocation FROM public.service_payment_allocations WHERE submission_id = p_submission_id;
    IF FOUND THEN
        IF allocation.payment_id = p_id AND allocation.quotation_id = p_quotation_id
            AND allocation.allocated_by = auth.uid() AND allocation.allocated_amount = p_amount
            AND allocation.allocation_type = 'allocation'
            AND allocation.allocation_notes = 'Combined confirmation and allocation'
            AND payment.verification_status = 'verified' AND payment.verified_by = auth.uid()
            AND payment.verification_notes = notes
        THEN
            RETURN allocation.id;
        END IF;
        RAISE EXCEPTION 'Submission key already used' USING ERRCODE = '40001';
    END IF;

    PERFORM public.verify_service_payment(p_id, p_expected_updated_at, 'verified', notes);
    RETURN public.allocate_service_payment(
        p_id, p_quotation_id, p_submission_id, p_amount, 'Combined confirmation and allocation'
    );
END;
$$;

CREATE FUNCTION private.close_settled_service_request()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    request_id uuid;
    quotation public.quotations%ROWTYPE;
BEGIN
    PERFORM private.lock_service_integrity();
    IF TG_TABLE_NAME = 'service_requests' THEN
        request_id := NEW.id;
    ELSE
        SELECT service_request_id INTO STRICT request_id
        FROM public.quotations WHERE id = NEW.quotation_id;
    END IF;

    SELECT q.* INTO quotation
    FROM public.quotations q JOIN public.service_requests r ON r.id = q.service_request_id
    WHERE r.id = request_id AND r.status = 'completed' AND q.status = 'accepted';
    IF NOT FOUND OR private.service_quotation_net_paid(quotation.id) IS DISTINCT FROM quotation.total_amount THEN
        RETURN NULL;
    END IF;

    UPDATE public.service_requests SET status = 'closed', closed_at = clock_timestamp(), closed_by = auth.uid()
    WHERE id = request_id AND status = 'completed';
    IF FOUND THEN
        INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, details)
        VALUES (auth.uid(), 'SERVICE_DELIVERY_TRANSITION', 'service_request', request_id,
            jsonb_build_object('module', 'services', 'from', 'completed', 'to', 'closed',
                'method', 'automatic_settlement', 'quotation_id', quotation.id));
    END IF;
    RETURN NULL;
END;
$$;

CREATE TRIGGER service_close_on_completion
AFTER UPDATE OF status ON public.service_requests
FOR EACH ROW WHEN (NEW.status = 'completed' AND OLD.status IS DISTINCT FROM NEW.status)
EXECUTE FUNCTION private.close_settled_service_request();

CREATE TRIGGER service_close_on_final_allocation
AFTER INSERT ON public.service_payment_allocations
FOR EACH ROW WHEN (NEW.allocation_type = 'allocation')
EXECUTE FUNCTION private.close_settled_service_request();

REVOKE ALL ON FUNCTION private.close_settled_service_request() FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;

REVOKE ALL ON FUNCTION public.prepare_and_issue_service_quotation(uuid, timestamptz, uuid, timestamptz, text, text, text, text, timestamptz, jsonb, numeric, numeric, numeric),
    public.confirm_and_allocate_service_payment(uuid, timestamptz, uuid, uuid, numeric, text)
FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.prepare_and_issue_service_quotation(uuid, timestamptz, uuid, timestamptz, text, text, text, text, timestamptz, jsonb, numeric, numeric, numeric),
    public.confirm_and_allocate_service_payment(uuid, timestamptz, uuid, uuid, numeric, text)
TO authenticated;

COMMIT;
