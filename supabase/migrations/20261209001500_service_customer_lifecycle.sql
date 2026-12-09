
BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- SERVICE CUSTOMER LIFECYCLE INTEGRATION
-- =====================================================

-- 1. Identify unresolved service obligations.
-- NULL department means all service departments.

CREATE FUNCTION private.service_customer_has_obligations(
    p_customer_id uuid,
    p_department text DEFAULT NULL
)
RETURNS boolean
LANGUAGE sql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$

    SELECT

        -- Unresolved operational requests.

        EXISTS (
            SELECT 1
            FROM public.service_requests r
            LEFT JOIN
                public.customer_registration_requests cr
                ON cr.id =
                    r.customer_registration_request_id
            WHERE (
                r.customer_id = p_customer_id
                OR cr.customer_id = p_customer_id
            )
            AND (
                p_department IS NULL
                OR r.department = p_department
            )
            AND r.status NOT IN (
                'closed',
                'rejected',
                'cancelled'
            )
        )

        OR

        -- Outstanding commercial obligations.

        EXISTS (
            SELECT 1
            FROM public.quotations q
            JOIN public.service_requests r
                ON r.id = q.service_request_id
            WHERE r.customer_id = p_customer_id
            AND (
                p_department IS NULL
                OR r.department = p_department
            )
            AND (
                q.status = 'issued'
                OR (
                    q.status = 'accepted'
                    AND private.service_quotation_net_paid(
                        q.id
                    ) IS DISTINCT FROM q.total_amount
                )
            )
        )

        OR

        -- Payments awaiting verification.

        EXISTS (
            SELECT 1
            FROM public.service_payments p
            WHERE p.customer_id = p_customer_id
            AND (
                p_department IS NULL
                OR p.department = p_department
            )
            AND p.verification_status =
                'pending_verification'
        )

        OR

        -- Verified funds requiring reconciliation.

        EXISTS (
            SELECT 1
            FROM public.service_payments p
            WHERE p.customer_id = p_customer_id
            AND (
                p_department IS NULL
                OR p.department = p_department
            )
            AND p.transaction_type = 'payment'
            AND p.verification_status = 'verified'
            AND private.service_payment_available_amount(
                p.id
            ) IS DISTINCT FROM 0::numeric
        );

$function$;


-- 2. Protect customer archival and department
-- deactivation.

CREATE FUNCTION private.guard_service_customer_lifecycle()
RETURNS trigger
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_customer_id uuid;
    v_department text;
BEGIN

    IF TG_TABLE_NAME = 'customers' THEN

        IF NEW.status = 'archived'
            AND OLD.status IS DISTINCT FROM NEW.status
        THEN
            v_customer_id := OLD.id;
            v_department := NULL;
        END IF;

    ELSIF TG_TABLE_NAME = 'customer_departments' THEN

        IF OLD.department IN (
            'professional_services',
            'it_solutions'
        )
        AND OLD.is_active
        AND NOT NEW.is_active
        THEN
            v_customer_id := OLD.customer_id;
            v_department := OLD.department;
        END IF;

    END IF;

    IF v_customer_id IS NOT NULL THEN

        PERFORM private.lock_service_integrity();

        IF private.service_customer_has_obligations(
            v_customer_id,
            v_department
        ) THEN
            RAISE EXCEPTION
                'Resolve outstanding service requests and financial obligations first.'
                USING ERRCODE = '23514';
        END IF;

    END IF;

    RETURN NEW;

END;
$function$;


-- 3. Prevent unsafe customer identity changes.
--
-- Until controlled service record transfer is
-- implemented, customers with linked service records
-- cannot be merged or have their customer type changed.
--
-- This safeguard does not alter existing Academy
-- merge protection.

CREATE FUNCTION private.prevent_unsafe_service_customer_merge()
RETURNS trigger
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN

    IF NEW.merged_into_customer_id IS DISTINCT FROM
        OLD.merged_into_customer_id

        OR NEW.customer_type IS DISTINCT FROM
            OLD.customer_type

    THEN

        PERFORM private.lock_service_integrity();

        IF EXISTS (
            SELECT 1
            FROM public.service_requests r
            WHERE r.customer_id = OLD.id
        )
        OR EXISTS (
            SELECT 1
            FROM public.service_payments p
            WHERE p.customer_id = OLD.id
        )
        THEN

            RAISE EXCEPTION
                'Customer has linked service records requiring controlled identity transfer.'
                USING ERRCODE = '23514';

        END IF;

    END IF;

    RETURN NEW;

END;
$function$;


-- 4. Install customer lifecycle protection.

CREATE TRIGGER customers_service_lifecycle_guard
    BEFORE UPDATE OF status
    ON public.customers
    FOR EACH ROW
    EXECUTE FUNCTION
        private.guard_service_customer_lifecycle();


CREATE TRIGGER
    customer_departments_service_lifecycle_guard
    BEFORE UPDATE OF is_active
    ON public.customer_departments
    FOR EACH ROW
    EXECUTE FUNCTION
        private.guard_service_customer_lifecycle();


-- 5. Install customer identity protection.

CREATE TRIGGER customers_service_integrity_guard
    BEFORE UPDATE OF
        merged_into_customer_id,
        customer_type
    ON public.customers
    FOR EACH ROW
    EXECUTE FUNCTION
        private.prevent_unsafe_service_customer_merge();


-- 6. Restrict internal helper execution.

REVOKE ALL ON FUNCTION
    private.service_customer_has_obligations(uuid, text),
    private.guard_service_customer_lifecycle(),
    private.prevent_unsafe_service_customer_merge()
FROM PUBLIC, anon, authenticated,
     service_role, bynatek_enquiry_gateway;


COMMENT ON FUNCTION
    private.service_customer_has_obligations(uuid, text)
IS
    'Identifies unresolved operational and financial service obligations.';

COMMENT ON FUNCTION
    private.guard_service_customer_lifecycle()
IS
    'Prevents archival and department deactivation while service obligations remain.';

COMMENT ON FUNCTION
    private.prevent_unsafe_service_customer_merge()
IS
    'Prevents unsafe identity changes pending controlled service record transfer.';

COMMIT;
