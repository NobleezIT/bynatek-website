-- BYNATEK DIGITAL LIMITED
-- Step 20.4.10(C)
-- Customer Security and Departmental Isolation
--
-- Uses synthetic records and simulated authenticated identities.
-- All fixture records are rolled back.

BEGIN;

-- =====================================================
-- 1. TEMPORARY TEST INFRASTRUCTURE
-- =====================================================

CREATE TEMP TABLE security_test_results (
    test_name TEXT NOT NULL,
    passed BOOLEAN NOT NULL
) ON COMMIT DROP;

CREATE TEMP TABLE security_test_staff (
    test_role TEXT PRIMARY KEY,
    staff_id UUID NOT NULL
) ON COMMIT DROP;

CREATE TEMP TABLE security_test_customers (
    test_label TEXT PRIMARY KEY,
    customer_id UUID NOT NULL
) ON COMMIT DROP;

CREATE TEMP TABLE security_test_enquiries (
    test_label TEXT PRIMARY KEY,
    enquiry_id UUID NOT NULL
) ON COMMIT DROP;

GRANT SELECT ON
    security_test_staff,
    security_test_customers,
    security_test_enquiries
TO authenticated;

GRANT INSERT ON security_test_results
TO authenticated;


-- =====================================================
-- 2. CREATE SYNTHETIC STAFF IDENTITIES
-- =====================================================

INSERT INTO security_test_staff
    (test_role, staff_id)
SELECT role_name, gen_random_uuid()
FROM unnest(ARRAY[
    'super_admin',
    'academy_manager',
    'services_manager',
    'expert_coordinator',
    'finance_officer',
    'content_manager',
    'inactive_staff',
    'multi_role'
]) AS role_name;

INSERT INTO auth.users (
    id,
    aud,
    role,
    email,
    created_at,
    updated_at
)
SELECT
    staff_id,
    'authenticated',
    'authenticated',
    staff_id::TEXT || '@example.invalid',
    now(),
    now()
FROM security_test_staff;

INSERT INTO public.staff_profiles (
    id,
    full_name,
    is_active
)
SELECT
    staff_id,
    'Security Test ' || test_role,
    test_role <> 'inactive_staff'
FROM security_test_staff;

INSERT INTO public.staff_roles (
    staff_id,
    role_id
)
SELECT
    s.staff_id,
    r.id
FROM security_test_staff s
JOIN public.roles r
    ON r.slug = CASE
        WHEN s.test_role = 'inactive_staff'
            THEN 'academy_manager'
        WHEN s.test_role = 'multi_role'
            THEN 'academy_manager'
        ELSE s.test_role
    END;

INSERT INTO public.staff_roles (
    staff_id,
    role_id
)
SELECT s.staff_id, r.id
FROM security_test_staff s
CROSS JOIN public.roles r
WHERE s.test_role = 'multi_role'
AND r.slug = 'services_manager';


-- =====================================================
-- 3. CREATE SYNTHETIC CUSTOMERS
-- =====================================================

INSERT INTO security_test_customers
    (test_label, customer_id)
SELECT label, gen_random_uuid()
FROM unnest(ARRAY[
    'academy',
    'professional_services',
    'it_solutions',
    'find_an_expert',
    'finance',
    'shared',
    'archived',
    'inactive_assignment',
    'unassigned'
]) AS label;

INSERT INTO public.customers (
    id,
    customer_type,
    full_name,
    email,
    state,
    city,
    source,
    status,
    archived_at,
    archived_by
)
SELECT
    customer_id,
    'individual',
    'Security Test ' || test_label,
    customer_id::TEXT || '@example.invalid',
    'Kano',
    'Kano',
    'manual',
    CASE
        WHEN test_label = 'archived'
            THEN 'archived'
        ELSE 'active'
    END,
    CASE
        WHEN test_label = 'archived'
            THEN now()
        ELSE NULL
    END,
    CASE
        WHEN test_label = 'archived'
            THEN (
                SELECT staff_id
                FROM security_test_staff
                WHERE test_role = 'super_admin'
            )
        ELSE NULL
    END
FROM security_test_customers;


-- =====================================================
-- 4. DEPARTMENTAL RELATIONSHIPS
-- =====================================================

INSERT INTO public.customer_departments (
    customer_id,
    department,
    is_active,
    assigned_by,
    deactivated_at,
    deactivated_by
)
SELECT
    c.customer_id,
    mapping.department,
    mapping.active,
    s.staff_id,
    CASE
        WHEN NOT mapping.active THEN now()
        ELSE NULL
    END,
    CASE
        WHEN NOT mapping.active THEN s.staff_id
        ELSE NULL
    END
FROM (
    VALUES
        ('academy', 'academy', true),
        ('professional_services',
            'professional_services', true),
        ('it_solutions', 'it_solutions', true),
        ('find_an_expert', 'find_an_expert', true),
        ('finance', 'finance', true),
        ('shared', 'academy', true),
        ('shared', 'professional_services', true),
        ('archived', 'academy', true),
        ('inactive_assignment', 'academy', false)
) AS mapping(label, department, active)
JOIN security_test_customers c
    ON c.test_label = mapping.label
CROSS JOIN security_test_staff s
WHERE s.test_role = 'super_admin';


-- =====================================================
-- 5. SYNTHETIC ENQUIRIES
-- =====================================================

INSERT INTO security_test_enquiries
    (test_label, enquiry_id)
SELECT label, gen_random_uuid()
FROM unnest(ARRAY[
    'academy',
    'professional_services',
    'it_solutions',
    'find_an_expert',
    'finance',
    'general'
]) AS label;

INSERT INTO public.contact_enquiries (
    id,
    full_name,
    email,
    category,
    subject,
    message,
    source,
    department,
    customer_id
)
SELECT
    e.enquiry_id,
    'Security Test ' || e.test_label,
    e.enquiry_id::TEXT || '@example.invalid',
    e.test_label,
    'Synthetic security test',
    'Temporary enquiry for authorisation testing.',
    'email',
    NULLIF(e.test_label, 'general'),
    (
        SELECT customer_id
        FROM security_test_customers
        WHERE test_label = 'finance'
        AND e.test_label = 'academy'
    )
FROM security_test_enquiries e;


-- =====================================================
-- 6. AUTHENTICATED ROLE SIMULATION
-- =====================================================

SET LOCAL ROLE authenticated;

DO $$
DECLARE
    v_staff RECORD;
    v_customer RECORD;
    v_enquiry RECORD;

    v_expected BOOLEAN;
    v_expected_full BOOLEAN;
    v_actual BOOLEAN;
    v_projection JSONB;

BEGIN

    FOR v_staff IN
        SELECT * FROM security_test_staff
    LOOP

        PERFORM set_config(
            'request.jwt.claim.sub',
            v_staff.staff_id::TEXT,
            true
        );

        PERFORM set_config(
            'request.jwt.claims',
            jsonb_build_object(
                'sub', v_staff.staff_id,
                'role', 'authenticated'
            )::TEXT,
            true
        );

        -- Confirm simulated identity.

        INSERT INTO security_test_results
        VALUES (
            v_staff.test_role || ': identity',
            COALESCE(
                auth.uid() = v_staff.staff_id,
                false
            )
        );


        -- =============================================
        -- CUSTOMER VISIBILITY
        -- =============================================

        FOR v_customer IN
            SELECT * FROM security_test_customers
        LOOP

            v_expected := CASE v_staff.test_role

                WHEN 'super_admin' THEN true

                WHEN 'academy_manager' THEN
                    v_customer.test_label IN (
                        'academy', 'shared'
                    )

                WHEN 'services_manager' THEN
                    v_customer.test_label IN (
                        'professional_services',
                        'it_solutions',
                        'shared'
                    )

                WHEN 'expert_coordinator' THEN
                    v_customer.test_label =
                        'find_an_expert'

                WHEN 'finance_officer' THEN
                    v_customer.test_label = 'finance'

                WHEN 'multi_role' THEN
                    v_customer.test_label IN (
                        'academy',
                        'professional_services',
                        'it_solutions',
                        'shared'
                    )

                ELSE false

            END;

            v_expected_full :=
                v_expected
                AND v_staff.test_role <>
                    'finance_officer';


            -- Actual direct SELECT under RLS.

            SELECT EXISTS (
                SELECT 1
                FROM public.customers
                WHERE id = v_customer.customer_id
            )
            INTO v_actual;

            INSERT INTO security_test_results
            VALUES (
                v_staff.test_role
                || ': direct customer SELECT: '
                || v_customer.test_label,
                v_actual = v_expected_full
            );


            -- Controlled customer details RPC.

            v_projection := NULL;
            v_actual := false;

            BEGIN

                SELECT public.get_customer_details(
                    v_customer.customer_id
                )
                INTO v_projection;

                v_actual := v_projection IS NOT NULL;

            EXCEPTION
                WHEN insufficient_privilege THEN
                    v_actual := false;
            END;

            INSERT INTO security_test_results
            VALUES (
                v_staff.test_role
                || ': customer details RPC: '
                || v_customer.test_label,
                v_actual = v_expected
            );


            -- Finance-only field restrictions.

            IF v_staff.test_role = 'finance_officer'
                AND v_customer.test_label = 'finance'
            THEN

                INSERT INTO security_test_results
                VALUES (
                    'Finance: restricted projection',
                    COALESCE(
                        v_projection->>'access_level'
                            = 'restricted'
                        AND NOT (
                            v_projection ?| ARRAY[
                                'state',
                                'city',
                                'source',
                                'status',
                                'created_by',
                                'updated_by',
                                'archived_by',
                                'archived_at',
                                'merged_into_customer_id',
                                'departments'
                            ]
                        ),
                        false
                    )
                );

            END IF;

        END LOOP;


        -- =============================================
        -- ENQUIRY VISIBILITY
        -- =============================================

        FOR v_enquiry IN
            SELECT * FROM security_test_enquiries
        LOOP

            v_expected := CASE v_staff.test_role

                WHEN 'super_admin' THEN true

                WHEN 'academy_manager' THEN
                    v_enquiry.test_label = 'academy'

                WHEN 'services_manager' THEN
                    v_enquiry.test_label IN (
                        'professional_services',
                        'it_solutions'
                    )

                WHEN 'expert_coordinator' THEN
                    v_enquiry.test_label =
                        'find_an_expert'

                WHEN 'finance_officer' THEN
                    v_enquiry.test_label = 'finance'

                WHEN 'multi_role' THEN
                    v_enquiry.test_label IN (
                        'academy',
                        'professional_services',
                        'it_solutions'
                    )

                ELSE false

            END;

            v_projection := NULL;
            v_actual := false;

            BEGIN

                SELECT public.get_contact_enquiry_details(
                    v_enquiry.enquiry_id
                )
                INTO v_projection;

                v_actual := v_projection IS NOT NULL;

            EXCEPTION
                WHEN insufficient_privilege THEN
                    v_actual := false;
            END;

            INSERT INTO security_test_results
            VALUES (
                v_staff.test_role
                || ': enquiry details RPC: '
                || v_enquiry.test_label,
                v_actual = v_expected
            );


            -- Academy enquiry linked to a finance-only
            -- customer must not disclose the customer ID.

            IF v_staff.test_role = 'academy_manager'
                AND v_enquiry.test_label = 'academy'
            THEN

                INSERT INTO security_test_results
                VALUES (
                    'Academy: hidden linked customer ID',
                    COALESCE(
                        NOT (v_projection ? 'customer_id'),
                        false
                    )
                );

            END IF;

        END LOOP;


        -- =============================================
        -- DIRECT MUTATION RESTRICTIONS
        -- =============================================

        BEGIN

            UPDATE public.customers
            SET full_name = 'Unauthorised update'
            WHERE id = (
                SELECT customer_id
                FROM security_test_customers
                WHERE test_label = 'academy'
            );

            INSERT INTO security_test_results
            VALUES (
                v_staff.test_role
                || ': direct update denied',
                false
            );

        EXCEPTION
            WHEN insufficient_privilege THEN

                INSERT INTO security_test_results
                VALUES (
                    v_staff.test_role
                    || ': direct update denied',
                    true
                );

        END;


        -- Direct enquiry reads must be denied.

        BEGIN

            PERFORM id
            FROM public.contact_enquiries
            LIMIT 1;

            INSERT INTO security_test_results
            VALUES (
                v_staff.test_role
                || ': direct enquiry SELECT denied',
                false
            );

        EXCEPTION
            WHEN insufficient_privilege THEN

                INSERT INTO security_test_results
                VALUES (
                    v_staff.test_role
                    || ': direct enquiry SELECT denied',
                    true
                );

        END;

    END LOOP;

END;
$$;


-- =====================================================
-- 7. RESTORE ORIGINAL DATABASE ROLE
-- =====================================================

RESET ROLE;


-- =====================================================
-- 8. CONSOLIDATED RESULTS
-- =====================================================

SELECT
    COUNT(*) AS total_tests,

    COUNT(*) FILTER (
        WHERE passed IS TRUE
    ) AS passed_tests,

    COUNT(*) FILTER (
        WHERE passed IS NOT TRUE
    ) AS failed_tests,

    COALESCE(
        STRING_AGG(
            test_name,
            '; ' ORDER BY test_name
        ) FILTER (
            WHERE passed IS NOT TRUE
        ),
        'None'
    ) AS failed_checks

FROM security_test_results;


-- =====================================================
-- 9. REMOVE ALL TEMPORARY FIXTURES
-- =====================================================

ROLLBACK;