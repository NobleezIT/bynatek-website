
BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- STEP 22.4.5A - SERVICE SECURITY HELPERS
-- =====================================================

-- 1. Service permission evaluation.
-- Unknown permissions and departments are denied.
-- Existing multi-role behaviour is preserved.

CREATE FUNCTION private.has_service_permission(
    p_permission text,
    p_department text
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$

    SELECT COALESCE(
        private.is_active_staff()
        AND p_department IN (
            'professional_services',
            'it_solutions'
        )
        AND CASE

            WHEN p_permission IN (
                'services.catalog.manage',
                'services.requests.view',
                'services.requests.manage',
                'services.quotations.manage',
                'services.delivery.manage'
            )
            THEN (
                private.is_super_admin()
                OR private.has_role('services_manager')
            )

            WHEN p_permission IN (
                'services.finance.view',
                'services.payments.record'
            )
            THEN (
                private.is_super_admin()
                OR private.has_role('services_manager')
                OR private.has_role('finance_officer')
            )

            WHEN p_permission IN (
                'services.payments.verify',
                'services.payments.allocate'
            )
            THEN (
                private.is_super_admin()
                OR private.has_role('finance_officer')
            )

            WHEN p_permission IN (
                'services.payments.reverse',
                'services.requests.reopen'
            )
            THEN private.is_super_admin()

            ELSE false

        END,
        false
    );

$function$;


-- 2. Mandatory permission guard.

CREATE FUNCTION private.require_service_permission(
    p_permission text,
    p_department text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$

BEGIN

    IF NOT private.has_service_permission(
        p_permission,
        p_department
    ) THEN

        RAISE EXCEPTION
            'You are not authorised to perform this service operation.'
            USING ERRCODE = '42501';

    END IF;

END;

$function$;


-- 3. Full operational access.

CREATE FUNCTION private.can_manage_services(
    p_department text
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$

    SELECT private.has_service_permission(
        'services.requests.manage',
        p_department
    );

$function$;


-- 4. Restricted financial access.
-- This does not grant access to operational request details.

CREATE FUNCTION private.can_access_service_finance(
    p_department text
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$

    SELECT private.has_service_permission(
        'services.finance.view',
        p_department
    );

$function$;


-- 5. Restrict direct execution.
-- Helpers are intended for controlled database operations.

REVOKE ALL ON FUNCTION
    private.has_service_permission(text, text)
FROM PUBLIC, anon, authenticated,
     service_role, bynatek_enquiry_gateway;

REVOKE ALL ON FUNCTION
    private.require_service_permission(text, text)
FROM PUBLIC, anon, authenticated,
     service_role, bynatek_enquiry_gateway;

REVOKE ALL ON FUNCTION
    private.can_manage_services(text)
FROM PUBLIC, anon, authenticated,
     service_role, bynatek_enquiry_gateway;

REVOKE ALL ON FUNCTION
    private.can_access_service_finance(text)
FROM PUBLIC, anon, authenticated,
     service_role, bynatek_enquiry_gateway;


COMMENT ON FUNCTION
    private.has_service_permission(text, text)
IS
    'Evaluates service permissions using existing active staff and role checks.';

COMMENT ON FUNCTION
    private.require_service_permission(text, text)
IS
    'Rejects unauthorised Professional Services and IT Solutions operations.';

COMMIT;
