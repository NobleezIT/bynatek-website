
BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- SERVICE PAYMENT AND ALLOCATION INTEGRITY
-- =====================================================

-- 1. Protect payment records and verification decisions.

CREATE FUNCTION private.guard_service_payment()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_original public.service_payments%ROWTYPE;
    v_reversed numeric;
BEGIN
    PERFORM private.lock_service_integrity();

    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION
            'Service payment records cannot be deleted.'
            USING ERRCODE = '23514';
    END IF;

    IF TG_OP = 'INSERT' THEN

        IF NEW.transaction_type = 'payment' THEN

            IF NEW.verification_status <>
                'pending_verification'
            THEN
                RAISE EXCEPTION
                    'New payments must await verification.'
                    USING ERRCODE = '23514';
            END IF;

            IF NOT private.service_customer_is_eligible(
                NEW.customer_id,
                NEW.department
            ) THEN
                RAISE EXCEPTION
                    'An eligible canonical customer is required.'
                    USING ERRCODE = '23514';
            END IF;

        ELSIF NEW.transaction_type = 'reversal' THEN

            SELECT *
            INTO v_original
            FROM public.service_payments
            WHERE id = NEW.original_payment_id;

            IF NOT FOUND
                OR v_original.transaction_type <>
                    'payment'
                OR v_original.verification_status <>
                    'verified'
            THEN
                RAISE EXCEPTION
                    'Only verified original payments can be reversed.'
                    USING ERRCODE = '23514';
            END IF;

            IF NEW.customer_id <>
                v_original.customer_id
                OR NEW.department <>
                    v_original.department
                OR NEW.currency <>
                    v_original.currency
            THEN
                RAISE EXCEPTION
                    'Payment reversal identity mismatch.'
                    USING ERRCODE = '23514';
            END IF;

            v_reversed :=
                private.service_payment_reversed_amount(
                    v_original.id
                );

            IF NEW.amount >
                v_original.amount - v_reversed
            THEN
                RAISE EXCEPTION
                    'Reversal exceeds remaining payment amount.'
                    USING ERRCODE = '23514';
            END IF;

        END IF;

        IF NEW.payment_date >
            (clock_timestamp()
                AT TIME ZONE 'Africa/Lagos')::date
        THEN
            RAISE EXCEPTION
                'Payment date cannot be in the future.'
                USING ERRCODE = '23514';
        END IF;

        RETURN NEW;

    END IF;

    -- Protect original financial information.
    -- Customer merge integration will be implemented
    -- separately through a controlled operation.

    IF ROW(
        NEW.id,
        NEW.payment_reference,
        NEW.submission_id,
        NEW.customer_id,
        NEW.department,
        NEW.transaction_type,
        NEW.original_payment_id,
        NEW.amount,
        NEW.currency,
        NEW.payment_method,
        NEW.transaction_reference,
        NEW.payment_date,
        NEW.recording_notes,
        NEW.reversal_reason,
        NEW.recorded_by,
        NEW.created_at
    ) IS DISTINCT FROM ROW(
        OLD.id,
        OLD.payment_reference,
        OLD.submission_id,
        OLD.customer_id,
        OLD.department,
        OLD.transaction_type,
        OLD.original_payment_id,
        OLD.amount,
        OLD.currency,
        OLD.payment_method,
        OLD.transaction_reference,
        OLD.payment_date,
        OLD.recording_notes,
        OLD.reversal_reason,
        OLD.recorded_by,
        OLD.created_at
    ) THEN
        RAISE EXCEPTION
            'Original payment information is immutable.'
            USING ERRCODE = '23514';
    END IF;

    IF OLD.transaction_type = 'reversal'
        OR OLD.verification_status <>
            'pending_verification'
    THEN
        RAISE EXCEPTION
            'Finalised financial records cannot be modified.'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.verification_status NOT IN (
        'verified',
        'rejected'
    ) THEN
        RAISE EXCEPTION
            'Invalid payment verification transition.'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.verified_by = OLD.recorded_by THEN
        RAISE EXCEPTION
            'Payments require independent verification.'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.verified_at > clock_timestamp() THEN
        RAISE EXCEPTION
            'Verification date cannot be in the future.'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;

END;
$function$;


-- 2. Protect allocations and allocation reversals.

CREATE FUNCTION private.guard_service_payment_allocation()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_payment public.service_payments%ROWTYPE;
    v_quotation public.quotations%ROWTYPE;
    v_request public.service_requests%ROWTYPE;
    v_original public.service_payment_allocations%ROWTYPE;

    v_available numeric;
    v_outstanding numeric;
    v_original_net numeric;
    v_reversal_allocated numeric;
BEGIN
    PERFORM private.lock_service_integrity();

    IF TG_OP <> 'INSERT' THEN
        RAISE EXCEPTION
            'Payment allocations are append-only records.'
            USING ERRCODE = '23514';
    END IF;

    SELECT *
    INTO v_payment
    FROM public.service_payments
    WHERE id = NEW.payment_id;

    IF NOT FOUND
        OR v_payment.verification_status <> 'verified'
    THEN
        RAISE EXCEPTION
            'Only verified transactions can be allocated.'
            USING ERRCODE = '23514';
    END IF;

    SELECT *
    INTO v_quotation
    FROM public.quotations
    WHERE id = NEW.quotation_id;

    IF NOT FOUND
        OR v_quotation.status <> 'accepted'
    THEN
        RAISE EXCEPTION
            'An accepted quotation is required.'
            USING ERRCODE = '23514';
    END IF;

    SELECT *
    INTO v_request
    FROM public.service_requests
    WHERE id = v_quotation.service_request_id;

    IF NOT FOUND
        OR v_request.customer_id IS DISTINCT FROM
            v_payment.customer_id
        OR v_request.department <>
            v_payment.department
    THEN
        RAISE EXCEPTION
            'Payment and quotation customer or department mismatch.'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.allocation_type = 'allocation' THEN

        IF v_payment.transaction_type <> 'payment' THEN
            RAISE EXCEPTION
                'Normal allocations require original payments.'
                USING ERRCODE = '23514';
        END IF;

        v_available :=
            private.service_payment_available_amount(
                v_payment.id
            );

        IF v_available IS NULL
            OR NEW.allocated_amount > v_available
        THEN
            RAISE EXCEPTION
                'Allocation exceeds available verified funds.'
                USING ERRCODE = '23514';
        END IF;

        v_outstanding :=
            v_quotation.total_amount
            -
            private.service_quotation_net_paid(
                v_quotation.id
            );

        IF NEW.allocated_amount > v_outstanding THEN
            RAISE EXCEPTION
                'Allocation exceeds outstanding quotation balance.'
                USING ERRCODE = '23514';
        END IF;

    ELSIF NEW.allocation_type = 'reversal' THEN

        IF v_payment.transaction_type <> 'reversal' THEN
            RAISE EXCEPTION
                'Allocation reversals require payment reversals.'
                USING ERRCODE = '23514';
        END IF;

        SELECT *
        INTO v_original
        FROM public.service_payment_allocations
        WHERE id = NEW.original_allocation_id;

        IF NOT FOUND
            OR v_original.allocation_type <>
                'allocation'
            OR v_original.payment_id IS DISTINCT FROM
                v_payment.original_payment_id
            OR v_original.quotation_id <>
                NEW.quotation_id
        THEN
            RAISE EXCEPTION
                'Invalid original allocation reference.'
                USING ERRCODE = '23514';
        END IF;

        v_original_net :=
            private.service_allocation_net_amount(
                v_original.id
            );

        IF v_original_net IS NULL
            OR NEW.allocated_amount > v_original_net
        THEN
            RAISE EXCEPTION
                'Reversal exceeds remaining allocation amount.'
                USING ERRCODE = '23514';
        END IF;

        SELECT COALESCE(
            SUM(a.allocated_amount),
            0::numeric
        )
        INTO v_reversal_allocated
        FROM public.service_payment_allocations a
        WHERE a.payment_id = v_payment.id
        AND a.allocation_type = 'reversal';

        IF v_reversal_allocated
            + NEW.allocated_amount
            > v_payment.amount
        THEN
            RAISE EXCEPTION
                'Allocation reversals exceed payment reversal amount.'
                USING ERRCODE = '23514';
        END IF;

    END IF;

    RETURN NEW;

END;
$function$;


-- 3. Deferred payment ledger reconciliation.
-- Allows a payment reversal and its corresponding
-- allocation reversals to be recorded atomically.

CREATE FUNCTION private.check_service_payment_ledger()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_payment_id uuid;
    v_original_id uuid;
    v_payment public.service_payments%ROWTYPE;
    v_original public.service_payments%ROWTYPE;

    v_reversed numeric;
    v_allocated numeric;
    v_reversal_allocated numeric;
BEGIN
    PERFORM private.lock_service_integrity();

    IF TG_TABLE_NAME = 'service_payments' THEN
        v_payment_id := NEW.id;
    ELSE
        v_payment_id := NEW.payment_id;
    END IF;

    SELECT *
    INTO v_payment
    FROM public.service_payments
    WHERE id = v_payment_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Financial ledger payment does not exist.'
            USING ERRCODE = '23503';
    END IF;

    IF v_payment.transaction_type = 'reversal' THEN

        v_original_id := v_payment.original_payment_id;

        SELECT COALESCE(
            SUM(a.allocated_amount),
            0::numeric
        )
        INTO v_reversal_allocated
        FROM public.service_payment_allocations a
        WHERE a.payment_id = v_payment.id
        AND a.allocation_type = 'reversal';

        IF v_reversal_allocated > v_payment.amount THEN
            RAISE EXCEPTION
                'Reversal allocation reconciliation failed.'
                USING ERRCODE = '23514';
        END IF;

    ELSE
        v_original_id := v_payment.id;
    END IF;

    SELECT *
    INTO v_original
    FROM public.service_payments
    WHERE id = v_original_id;

    IF NOT FOUND
        OR v_original.transaction_type <> 'payment'
    THEN
        RAISE EXCEPTION
            'Original payment reconciliation failed.'
            USING ERRCODE = '23514';
    END IF;

    v_reversed :=
        private.service_payment_reversed_amount(
            v_original.id
        );

    v_allocated :=
        private.service_payment_net_allocated(
            v_original.id
        );

    IF v_reversed < 0
        OR v_reversed > v_original.amount
        OR v_allocated < 0
        OR v_allocated >
            v_original.amount - v_reversed
    THEN
        RAISE EXCEPTION
            'Payment ledger balance is inconsistent.'
            USING ERRCODE = '23514';
    END IF;

    IF v_original.verification_status <> 'verified'
        AND (
            v_allocated <> 0
            OR v_reversed <> 0
        )
    THEN
        RAISE EXCEPTION
            'Unverified payment contains financial movements.'
            USING ERRCODE = '23514';
    END IF;

    RETURN NULL;

END;
$function$;


-- 4. Deferred quotation balance reconciliation.

CREATE FUNCTION private.check_service_quotation_balance()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_total numeric;
    v_net_paid numeric;
BEGIN
    PERFORM private.lock_service_integrity();

    SELECT q.total_amount
    INTO v_total
    FROM public.quotations q
    WHERE q.id = NEW.quotation_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Allocation quotation does not exist.'
            USING ERRCODE = '23503';
    END IF;

    v_net_paid :=
        private.service_quotation_net_paid(
            NEW.quotation_id
        );

    IF v_net_paid < 0
        OR v_net_paid > v_total
    THEN
        RAISE EXCEPTION
            'Quotation financial balance is inconsistent.'
            USING ERRCODE = '23514';
    END IF;

    RETURN NULL;

END;
$function$;


-- 5. Install immediate integrity triggers.

CREATE TRIGGER service_payments_integrity_guard
    BEFORE INSERT OR UPDATE OR DELETE
    ON public.service_payments
    FOR EACH ROW
    EXECUTE FUNCTION private.guard_service_payment();

CREATE TRIGGER service_allocations_integrity_guard
    BEFORE INSERT OR UPDATE OR DELETE
    ON public.service_payment_allocations
    FOR EACH ROW
    EXECUTE FUNCTION
        private.guard_service_payment_allocation();


-- 6. Install deferred financial reconciliation.

CREATE CONSTRAINT TRIGGER
    service_payments_ledger_reconciliation
    AFTER INSERT OR UPDATE
    ON public.service_payments
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW
    EXECUTE FUNCTION
        private.check_service_payment_ledger();

CREATE CONSTRAINT TRIGGER
    service_allocations_ledger_reconciliation
    AFTER INSERT
    ON public.service_payment_allocations
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW
    EXECUTE FUNCTION
        private.check_service_payment_ledger();

CREATE CONSTRAINT TRIGGER
    service_allocations_quotation_reconciliation
    AFTER INSERT
    ON public.service_payment_allocations
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW
    EXECUTE FUNCTION
        private.check_service_quotation_balance();


-- 7. Restrict direct execution.

REVOKE ALL ON FUNCTION
    private.guard_service_payment(),
    private.guard_service_payment_allocation(),
    private.check_service_payment_ledger(),
    private.check_service_quotation_balance()
FROM PUBLIC, anon, authenticated,
     service_role, bynatek_enquiry_gateway;


COMMENT ON FUNCTION private.guard_service_payment()
IS
    'Protects original payment information, verification decisions and reversal limits.';

COMMENT ON FUNCTION
    private.guard_service_payment_allocation()
IS
    'Enforces verified funds, customer consistency, allocation limits and append-only records.';

COMMENT ON FUNCTION private.check_service_payment_ledger()
IS
    'Reconciles original payments and linked reversals before transaction completion.';

COMMENT ON FUNCTION private.check_service_quotation_balance()
IS
    'Prevents negative or excessive quotation settlement balances.';

COMMIT;
