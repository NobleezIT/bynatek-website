
BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- STEP 21.4.4 - ACADEMY SECURITY HELPERS
-- =====================================================


-- 1. Academy permission evaluation
--
-- Reuses existing active staff and role checks.
-- Multiple roles retain the union of permissions.
-- Unknown permissions are denied by default.

CREATE FUNCTION private.has_academy_permission(
    p_permission TEXT
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$

    SELECT
        private.is_active_staff()
        AND COALESCE(

            CASE

                WHEN p_permission IN (
                    'academy.courses.view',
                    'academy.cohorts.view',
                    'academy.enrollments.view',
                    'academy.payments.view',
                    'academy.payments.record'
                )
                THEN (
                    private.is_super_admin()
                    OR private.has_role('academy_manager')
                    OR private.has_role('finance_officer')
                )

                WHEN p_permission IN (
                    'academy.manage',
                    'academy.courses.manage',
                    'academy.courses.publish',
                    'academy.cohorts.manage',
                    'academy.registrations.view',
                    'academy.registrations.create',
                    'academy.registrations.review',
                    'academy.enrollments.manage'
                )
                THEN (
                    private.is_super_admin()
                    OR private.has_role('academy_manager')
                )

                WHEN p_permission =
                    'academy.payments.verify'
                THEN (
                    private.is_super_admin()
                    OR private.has_role('finance_officer')
                )

                WHEN p_permission IN (
                    'academy.courses.archive',
                    'academy.fees.manage'
                )
                THEN private.is_super_admin()

                ELSE false

            END,

            false
        );

$function$;


-- 2. Mandatory Academy permission guard

CREATE FUNCTION private.require_academy_permission(
    p_permission TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$

BEGIN

    IF NOT private.has_academy_permission(
        p_permission
    ) THEN

        RAISE EXCEPTION
            'You are not authorised to perform this Academy operation.'
            USING ERRCODE = '42501';

    END IF;

END;

$function$;


-- 3. Super Administrator-only Academy operations
--
-- Used for payment reversals and other explicitly
-- restricted operations.

CREATE FUNCTION private.require_academy_super_admin()
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$

BEGIN

    IF NOT private.is_super_admin() THEN

        RAISE EXCEPTION
            'This Academy operation requires a Super Administrator.'
            USING ERRCODE = '42501';

    END IF;

END;

$function$;


-- 4. Full Academy management access
--
-- Finance Officer alone does not qualify.
-- Combined roles retain their approved permissions.

CREATE FUNCTION private.can_manage_academy()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$

    SELECT private.has_academy_permission(
        'academy.manage'
    );

$function$;


-- 5. Restricted financial access

CREATE FUNCTION private.can_access_academy_finance()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$

    SELECT private.has_academy_permission(
        'academy.payments.view'
    );

$function$;


-- 6. Determine whether a customer is eligible
-- for new Academy activity.
--
-- This is a business eligibility check.
-- It is not an authorisation check.
--
-- Existing customer lifecycle and departmental
-- relationships remain authoritative.

CREATE FUNCTION private.is_academy_customer_eligible(
    p_customer_id UUID
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$

    SELECT EXISTS (

        SELECT 1
        FROM public.customers AS c

        JOIN public.customer_departments AS cd
            ON cd.customer_id = c.id

        WHERE c.id = p_customer_id

            AND c.status IN (
                'prospect',
                'active'
            )

            AND c.merged_into_customer_id IS NULL

            AND cd.department = 'academy'

            AND cd.is_active = true

    );

$function$;


-- 7. Mandatory customer eligibility guard
--
-- Must be used alongside operation-specific
-- authorisation and transaction locking.

CREATE FUNCTION private.require_academy_customer(
    p_customer_id UUID
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$

BEGIN

    IF NOT private.is_academy_customer_eligible(
        p_customer_id
    ) THEN

        RAISE EXCEPTION
            'The customer is not eligible for new Academy activity.'
            USING ERRCODE = '23514';

    END IF;

END;

$function$;


-- 8. Full Academy customer access
--
-- Academy-specific access must not be inferred
-- merely from another departmental assignment.

CREATE FUNCTION private.can_view_academy_customer_full(
    p_customer_id UUID
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$

    SELECT

        private.is_active_staff()

        AND EXISTS (

            SELECT 1
            FROM public.customers AS c

            WHERE c.id = p_customer_id

            AND (

                private.is_super_admin()

                OR (

                    private.has_role('academy_manager')

                    AND c.status <> 'archived'

                    AND EXISTS (

                        SELECT 1
                        FROM public.customer_departments AS cd

                        WHERE cd.customer_id = c.id

                            AND cd.department = 'academy'

                            AND cd.is_active = true

                    )

                )

            )

        );

$function$;


-- 9. Restrict execution privileges.
--
-- These helpers are internal implementation
-- functions, not client-facing RPC endpoints.

REVOKE ALL ON FUNCTION
    private.has_academy_permission(TEXT),
    private.require_academy_permission(TEXT),
    private.require_academy_super_admin(),
    private.can_manage_academy(),
    private.can_access_academy_finance(),
    private.is_academy_customer_eligible(UUID),
    private.require_academy_customer(UUID),
    private.can_view_academy_customer_full(UUID)

FROM PUBLIC,
     anon,
     authenticated,
     service_role,
     bynatek_enquiry_gateway;


-- 10. Function documentation

COMMENT ON FUNCTION
    private.has_academy_permission(TEXT)
IS
    'Evaluates approved Academy permissions using existing active staff roles. Unknown permissions are denied.';

COMMENT ON FUNCTION
    private.require_academy_permission(TEXT)
IS
    'Mandatory operation-specific Academy permission guard.';

COMMENT ON FUNCTION
    private.require_academy_super_admin()
IS
    'Restricts sensitive Academy operations to active Super Administrators.';

COMMENT ON FUNCTION
    private.can_manage_academy()
IS
    'Identifies authorised Academy management staff.';

COMMENT ON FUNCTION
    private.can_access_academy_finance()
IS
    'Identifies staff eligible for controlled Academy financial projections.';

COMMENT ON FUNCTION
    private.is_academy_customer_eligible(UUID)
IS
    'Checks canonical customer lifecycle and active Academy departmental membership. Does not authorise access.';

COMMENT ON FUNCTION
    private.require_academy_customer(UUID)
IS
    'Rejects new Academy activity for ineligible customers.';

COMMENT ON FUNCTION
    private.can_view_academy_customer_full(UUID)
IS
    'Checks full Academy customer access without granting Finance Officer access to unrestricted personal information.';

COMMIT;
