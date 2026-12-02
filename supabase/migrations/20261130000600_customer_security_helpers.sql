BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- Step 20.4.7: Customer Management Security Helpers
-- =====================================================


-- =====================================================
-- 1. DEPARTMENTAL ACCESS
-- =====================================================

CREATE FUNCTION private.can_access_department(
    required_department TEXT
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT
        private.is_active_staff()
        AND (
            CASE required_department

                WHEN 'academy' THEN
                    private.is_super_admin()
                    OR private.has_role('academy_manager')

                WHEN 'professional_services' THEN
                    private.is_super_admin()
                    OR private.has_role('services_manager')

                WHEN 'it_solutions' THEN
                    private.is_super_admin()
                    OR private.has_role('services_manager')

                WHEN 'find_an_expert' THEN
                    private.is_super_admin()
                    OR private.has_role('expert_coordinator')

                WHEN 'finance' THEN
                    private.is_super_admin()
                    OR private.has_role('finance_officer')

                ELSE false

            END
        );
$$;


-- =====================================================
-- 2. GENERAL CUSTOMER VISIBILITY
-- =====================================================

CREATE FUNCTION private.can_view_customer(
    target_customer_id UUID
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT
        private.is_active_staff()
        AND EXISTS (
            SELECT 1
            FROM public.customers AS c
            WHERE c.id = target_customer_id
            AND (
                private.is_super_admin()

                OR (
                    c.status <> 'archived'

                    AND EXISTS (
                        SELECT 1
                        FROM public.customer_departments AS cd
                        WHERE cd.customer_id = c.id
                        AND cd.is_active = true
                        AND private.can_access_department(
                            cd.department
                        )
                    )
                )
            )
        );
$$;


-- =====================================================
-- 3. FULL CUSTOMER RECORD VISIBILITY
-- =====================================================

CREATE FUNCTION private.can_view_customer_full(
    target_customer_id UUID
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT
        private.is_active_staff()
        AND EXISTS (
            SELECT 1
            FROM public.customers AS c
            WHERE c.id = target_customer_id
            AND (
                private.is_super_admin()

                OR (
                    c.status <> 'archived'

                    AND EXISTS (
                        SELECT 1
                        FROM public.customer_departments AS cd
                        WHERE cd.customer_id = c.id
                        AND cd.is_active = true
                        AND cd.department IN (
                            'academy',
                            'professional_services',
                            'it_solutions',
                            'find_an_expert'
                        )
                        AND private.can_access_department(
                            cd.department
                        )
                    )
                )
            )
        );
$$;


-- =====================================================
-- 4. CONTACT ENQUIRY VISIBILITY
-- =====================================================

CREATE FUNCTION private.can_view_enquiry(
    target_enquiry_id UUID
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT
        private.is_active_staff()
        AND EXISTS (
            SELECT 1
            FROM public.contact_enquiries AS ce
            WHERE ce.id = target_enquiry_id
            AND (
                private.is_super_admin()

                OR (
                    ce.department IS NOT NULL
                    AND private.can_access_department(
                        ce.department
                    )
                )
            )
        );
$$;


-- =====================================================
-- 5. CUSTOMER REGISTRATION REQUEST ELIGIBILITY
-- =====================================================

CREATE FUNCTION private.can_create_department_customer(
    required_department TEXT
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT
        private.is_active_staff()

        AND COALESCE(
            required_department IN (
                'academy',
                'professional_services',
                'it_solutions',
                'find_an_expert'
            ),
            false
        )

        AND private.can_access_department(
            required_department
        );
$$;


-- =====================================================
-- 6. RESTRICT FUNCTION EXECUTION
-- =====================================================

REVOKE ALL ON FUNCTION
    private.can_access_department(TEXT)
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION
    private.can_view_customer(UUID)
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION
    private.can_view_customer_full(UUID)
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION
    private.can_view_enquiry(UUID)
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION
    private.can_create_department_customer(TEXT)
FROM PUBLIC, anon, authenticated;


-- Allow authenticated execution for authorised
-- database policies and controlled operations.

GRANT EXECUTE ON FUNCTION
    private.can_access_department(TEXT)
TO authenticated;

GRANT EXECUTE ON FUNCTION
    private.can_view_customer(UUID)
TO authenticated;

GRANT EXECUTE ON FUNCTION
    private.can_view_customer_full(UUID)
TO authenticated;

GRANT EXECUTE ON FUNCTION
    private.can_view_enquiry(UUID)
TO authenticated;

GRANT EXECUTE ON FUNCTION
    private.can_create_department_customer(TEXT)
TO authenticated;


-- =====================================================
-- 7. DOCUMENTATION
-- =====================================================

COMMENT ON FUNCTION private.can_access_department(TEXT)
IS 'Checks active staff authorisation for an approved department.';

COMMENT ON FUNCTION private.can_view_customer(UUID)
IS 'Checks customer visibility through active departmental relationships or super administrator privileges.';

COMMENT ON FUNCTION private.can_view_customer_full(UUID)
IS 'Checks full customer record access, excluding finance-only access.';

COMMENT ON FUNCTION private.can_view_enquiry(UUID)
IS 'Checks enquiry visibility using its current department.';

COMMENT ON FUNCTION
    private.can_create_department_customer(TEXT)
IS 'Checks eligibility to submit a departmental customer registration request. Does not authorise direct customer insertion.';

COMMIT;