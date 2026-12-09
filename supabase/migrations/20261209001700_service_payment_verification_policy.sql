BEGIN;

CREATE OR REPLACE FUNCTION private.guard_service_payment()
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

    IF TG_OP = 'UPDATE' AND NEW.customer_id IS DISTINCT FROM OLD.customer_id
        AND private.is_service_merge_transfer(OLD.customer_id, NEW.customer_id) THEN
        IF (to_jsonb(NEW) - ARRAY['customer_id','updated_at']) IS DISTINCT FROM
           (to_jsonb(OLD) - ARRAY['customer_id','updated_at']) THEN
            RAISE EXCEPTION 'Merge may only transfer customer identity.' USING ERRCODE = '23514';
        END IF;
        RETURN NEW;
    END IF;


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

    -- Verification actor must be the authenticated authorised staff member.
    IF auth.uid() IS NULL OR NEW.verified_by IS DISTINCT FROM auth.uid()
       OR NOT private.has_service_permission('services.payments.verify', OLD.department) THEN
        RAISE EXCEPTION 'Unauthorised payment verification.' USING ERRCODE = '42501';
    END IF;

    IF NEW.verified_by = OLD.recorded_by THEN
        IF NOT COALESCE(private.is_super_admin(), false) THEN
            RAISE EXCEPTION 'Payments require independent verification.' USING ERRCODE = '42501';
        END IF;
        IF NULLIF(btrim(NEW.verification_notes), '') IS NULL THEN
            RAISE EXCEPTION 'Self-verification requires explicit justification.' USING ERRCODE = '23514';
        END IF;
        INSERT INTO public.audit_logs(actor_id, action, entity_type, entity_id, details)
        VALUES (auth.uid(), 'SERVICE_PAYMENT_SELF_VERIFICATION', 'service_payment', OLD.id,
            jsonb_build_object('module', 'services', 'department', OLD.department,
                'decision', NEW.verification_status, 'reason', NEW.verification_notes,
                'recorded_by', OLD.recorded_by, 'verified_at', NEW.verified_at));
    END IF;

    IF NEW.verified_at > clock_timestamp() THEN
        RAISE EXCEPTION
            'Verification date cannot be in the future.'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;

END;
$function$;


REVOKE ALL ON FUNCTION private.guard_service_payment() FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
COMMIT;
