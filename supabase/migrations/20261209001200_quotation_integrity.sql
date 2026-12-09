
BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- QUOTATION INTEGRITY AND IMMUTABILITY
-- =====================================================

-- 1. Protect quotation records and revision history.

CREATE FUNCTION private.guard_service_quotation()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_request public.service_requests%ROWTYPE;
    v_previous public.quotations%ROWTYPE;
    v_latest_revision integer;
    v_item_count bigint;
    v_subtotal numeric;
BEGIN
    PERFORM private.lock_service_integrity();

    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION
            'Quotation records cannot be deleted.'
            USING ERRCODE = '23514';
    END IF;

    SELECT *
    INTO v_request
    FROM public.service_requests
    WHERE id = NEW.service_request_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Service request does not exist.'
            USING ERRCODE = '23503';
    END IF;

    -- New quotations must begin as drafts.

    IF TG_OP = 'INSERT' THEN

        IF NEW.status <> 'draft' THEN
            RAISE EXCEPTION
                'New quotations must begin as drafts.'
                USING ERRCODE = '23514';
        END IF;

        IF NEW.subtotal <> 0 THEN
            RAISE EXCEPTION
                'New quotations must begin with a zero subtotal.'
                USING ERRCODE = '23514';
        END IF;

        IF v_request.status NOT IN (
            'quotation_pending',
            'quoted'
        ) THEN
            RAISE EXCEPTION
                'Service request is not ready for quotation.'
                USING ERRCODE = '23514';
        END IF;

        IF NOT private.service_customer_is_eligible(
            v_request.customer_id,
            v_request.department
        ) THEN
            RAISE EXCEPTION
                'An eligible canonical customer is required.'
                USING ERRCODE = '23514';
        END IF;

        IF EXISTS (
            SELECT 1
            FROM public.quotations q
            WHERE q.service_request_id =
                NEW.service_request_id
            AND q.status = 'accepted'
        ) THEN
            RAISE EXCEPTION
                'Accepted quotations cannot be revised.'
                USING ERRCODE = '23514';
        END IF;

        SELECT COALESCE(MAX(q.revision_number), 0)
        INTO v_latest_revision
        FROM public.quotations q
        WHERE q.service_request_id =
            NEW.service_request_id;

        IF NEW.revision_number <>
            v_latest_revision + 1
        THEN
            RAISE EXCEPTION
                'Quotation revisions must be sequential.'
                USING ERRCODE = '23514';
        END IF;

        IF NEW.revision_number > 1 THEN

            SELECT *
            INTO v_previous
            FROM public.quotations q
            WHERE q.id = NEW.previous_quotation_id
            AND q.service_request_id =
                NEW.service_request_id;

            IF NOT FOUND
                OR v_previous.revision_number <>
                    NEW.revision_number - 1
                OR v_previous.status = 'draft'
            THEN
                RAISE EXCEPTION
                    'Invalid preceding quotation revision.'
                    USING ERRCODE = '23514';
            END IF;

        END IF;

        RETURN NEW;

    END IF;

    -- Protect immutable identity and revision metadata.

    IF ROW(
        NEW.id,
        NEW.quotation_reference,
        NEW.submission_id,
        NEW.service_request_id,
        NEW.revision_number,
        NEW.previous_quotation_id,
        NEW.created_by,
        NEW.created_at
    ) IS DISTINCT FROM ROW(
        OLD.id,
        OLD.quotation_reference,
        OLD.submission_id,
        OLD.service_request_id,
        OLD.revision_number,
        OLD.previous_quotation_id,
        OLD.created_by,
        OLD.created_at
    ) THEN
        RAISE EXCEPTION
            'Quotation identity and revision metadata are immutable.'
            USING ERRCODE = '23514';
    END IF;

    -- Terminal quotations cannot be modified.

    IF OLD.status IN (
        'accepted',
        'declined',
        'expired',
        'superseded',
        'withdrawn'
    ) THEN
        RAISE EXCEPTION
            'Terminal quotation records cannot be modified.'
            USING ERRCODE = '23514';
    END IF;

    -- Commercial terms become immutable after issuance.

    IF OLD.status = 'issued' THEN

        IF ROW(
            NEW.scope_of_work,
            NEW.delivery_timeframe,
            NEW.terms,
            NEW.currency,
            NEW.subtotal,
            NEW.discount_amount,
            NEW.tax_amount,
            NEW.required_initial_payment,
            NEW.payment_terms,
            NEW.valid_until,
            NEW.issued_by,
            NEW.issued_at
        ) IS DISTINCT FROM ROW(
            OLD.scope_of_work,
            OLD.delivery_timeframe,
            OLD.terms,
            OLD.currency,
            OLD.subtotal,
            OLD.discount_amount,
            OLD.tax_amount,
            OLD.required_initial_payment,
            OLD.payment_terms,
            OLD.valid_until,
            OLD.issued_by,
            OLD.issued_at
        ) THEN
            RAISE EXCEPTION
                'Issued quotation terms cannot be modified.'
                USING ERRCODE = '23514';
        END IF;

    END IF;

    -- Validate permitted status transitions.

    IF NEW.status IS DISTINCT FROM OLD.status THEN

        IF NOT (
            (
                OLD.status = 'draft'
                AND NEW.status IN (
                    'issued',
                    'withdrawn'
                )
            )
            OR (
                OLD.status = 'issued'
                AND NEW.status IN (
                    'accepted',
                    'declined',
                    'expired',
                    'superseded',
                    'withdrawn'
                )
            )
        ) THEN
            RAISE EXCEPTION
                'Invalid quotation status transition.'
                USING ERRCODE = '23514';
        END IF;

    END IF;

    -- Reconcile subtotal against actual quotation items.

    v_subtotal :=
        private.service_quotation_item_subtotal(NEW.id);

    IF NEW.subtotal IS DISTINCT FROM v_subtotal THEN
        RAISE EXCEPTION
            'Quotation subtotal does not match its items.'
            USING ERRCODE = '23514';
    END IF;

    -- Issuance requirements.

    IF OLD.status = 'draft'
        AND NEW.status = 'issued'
    THEN

        IF v_request.status NOT IN (
            'quotation_pending',
            'quoted'
        ) THEN
            RAISE EXCEPTION
                'Service request is not ready for issuance.'
                USING ERRCODE = '23514';
        END IF;

        IF NOT private.service_customer_is_eligible(
            v_request.customer_id,
            v_request.department
        ) THEN
            RAISE EXCEPTION
                'Customer is not eligible for quotation issuance.'
                USING ERRCODE = '23514';
        END IF;

        SELECT COUNT(*)
        INTO v_item_count
        FROM public.quotation_items
        WHERE quotation_id = NEW.id;

        IF v_item_count = 0 THEN
            RAISE EXCEPTION
                'Quotation must contain at least one item.'
                USING ERRCODE = '23514';
        END IF;

        IF NEW.valid_until <= clock_timestamp()
            OR NEW.issued_at > clock_timestamp()
        THEN
            RAISE EXCEPTION
                'Invalid quotation issuance or validity date.'
                USING ERRCODE = '23514';
        END IF;

        IF EXISTS (
            SELECT 1
            FROM public.quotations q
            WHERE q.service_request_id =
                NEW.service_request_id
            AND q.id <> NEW.id
            AND (
                q.status IN ('issued', 'accepted')
                OR q.revision_number >
                    NEW.revision_number
            )
        ) THEN
            RAISE EXCEPTION
                'A conflicting or newer quotation exists.'
                USING ERRCODE = '23514';
        END IF;

    END IF;

    -- Acceptance requirements.

    IF OLD.status = 'issued'
        AND NEW.status = 'accepted'
    THEN

        IF v_request.status <> 'quoted' THEN
            RAISE EXCEPTION
                'Service request is not awaiting quotation acceptance.'
                USING ERRCODE = '23514';
        END IF;

        IF NOT private.service_customer_is_eligible(
            v_request.customer_id,
            v_request.department
        ) THEN
            RAISE EXCEPTION
                'Customer is not eligible for quotation acceptance.'
                USING ERRCODE = '23514';
        END IF;

        IF clock_timestamp() > OLD.valid_until
            OR NEW.accepted_at > clock_timestamp()
        THEN
            RAISE EXCEPTION
                'Quotation acceptance period is invalid.'
                USING ERRCODE = '23514';
        END IF;

        IF EXISTS (
            SELECT 1
            FROM public.quotations q
            WHERE q.service_request_id =
                NEW.service_request_id
            AND q.id <> NEW.id
            AND q.status IN ('issued', 'accepted')
        ) THEN
            RAISE EXCEPTION
                'A conflicting quotation exists.'
                USING ERRCODE = '23514';
        END IF;

    END IF;

    -- A quotation cannot expire prematurely.

    IF OLD.status = 'issued'
        AND NEW.status = 'expired'
        AND clock_timestamp() < OLD.valid_until
    THEN
        RAISE EXCEPTION
            'Quotation validity period has not ended.'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;

END;
$function$;


-- 2. Protect quotation items.

CREATE FUNCTION private.guard_service_quotation_item()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_quotation_id uuid;
    v_status text;
BEGIN
    PERFORM private.lock_service_integrity();

    IF TG_OP = 'DELETE' THEN
        v_quotation_id := OLD.quotation_id;
    ELSE
        v_quotation_id := NEW.quotation_id;
    END IF;

    IF TG_OP = 'UPDATE' THEN

        IF ROW(
            NEW.id,
            NEW.quotation_id,
            NEW.created_at
        ) IS DISTINCT FROM ROW(
            OLD.id,
            OLD.quotation_id,
            OLD.created_at
        ) THEN
            RAISE EXCEPTION
                'Quotation item identity cannot be modified.'
                USING ERRCODE = '23514';
        END IF;

    END IF;

    SELECT q.status
    INTO v_status
    FROM public.quotations q
    WHERE q.id = v_quotation_id;

    IF NOT FOUND OR v_status <> 'draft' THEN
        RAISE EXCEPTION
            'Quotation items can only be changed in drafts.'
            USING ERRCODE = '23514';
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    RETURN NEW;

END;
$function$;


-- 3. Deferred subtotal reconciliation.
-- Allows controlled operations to modify items and
-- reconcile the parent subtotal within one transaction.

CREATE FUNCTION private.check_service_quotation_subtotal()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_quotation_id uuid;
    v_stored_subtotal numeric;
    v_actual_subtotal numeric;
BEGIN
    PERFORM private.lock_service_integrity();

    IF TG_TABLE_NAME = 'quotations' THEN
        v_quotation_id := NEW.id;

    ELSIF TG_OP = 'DELETE' THEN
        v_quotation_id := OLD.quotation_id;

    ELSE
        v_quotation_id := NEW.quotation_id;

    END IF;

    SELECT q.subtotal
    INTO v_stored_subtotal
    FROM public.quotations q
    WHERE q.id = v_quotation_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Quotation subtotal parent does not exist.'
            USING ERRCODE = '23503';
    END IF;

    v_actual_subtotal :=
        private.service_quotation_item_subtotal(
            v_quotation_id
        );

    IF v_stored_subtotal IS DISTINCT FROM
        v_actual_subtotal
    THEN
        RAISE EXCEPTION
            'Quotation subtotal reconciliation failed.'
            USING ERRCODE = '23514';
    END IF;

    RETURN NULL;

END;
$function$;


-- 4. Install quotation protection triggers.

CREATE TRIGGER quotations_integrity_guard
    BEFORE INSERT OR UPDATE OR DELETE
    ON public.quotations
    FOR EACH ROW
    EXECUTE FUNCTION
        private.guard_service_quotation();

CREATE TRIGGER quotation_items_integrity_guard
    BEFORE INSERT OR UPDATE OR DELETE
    ON public.quotation_items
    FOR EACH ROW
    EXECUTE FUNCTION
        private.guard_service_quotation_item();


-- 5. Install deferred reconciliation triggers.

CREATE CONSTRAINT TRIGGER
    quotations_subtotal_reconciliation
    AFTER INSERT OR UPDATE
    ON public.quotations
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW
    EXECUTE FUNCTION
        private.check_service_quotation_subtotal();

CREATE CONSTRAINT TRIGGER
    quotation_items_subtotal_reconciliation
    AFTER INSERT OR UPDATE OR DELETE
    ON public.quotation_items
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW
    EXECUTE FUNCTION
        private.check_service_quotation_subtotal();


-- 6. Restrict direct function execution.

REVOKE ALL ON FUNCTION
    private.guard_service_quotation(),
    private.guard_service_quotation_item(),
    private.check_service_quotation_subtotal()
FROM PUBLIC, anon, authenticated,
     service_role, bynatek_enquiry_gateway;

COMMENT ON FUNCTION private.guard_service_quotation()
IS
    'Protects quotation identity, revision history, commercial terms and status transitions.';

COMMENT ON FUNCTION private.guard_service_quotation_item()
IS
    'Restricts quotation item modifications to draft quotations.';

COMMENT ON FUNCTION
    private.check_service_quotation_subtotal()
IS
    'Enforces quotation subtotal reconciliation before transaction completion.';

COMMIT;
