BEGIN;

-- BYNATEK DIGITAL LIMITED
-- Step 20.4.10(D)
-- Controlled database operations verification

CREATE TEMP TABLE operation_test_results (
    test_name TEXT NOT NULL,
    passed BOOLEAN NOT NULL
) ON COMMIT DROP;

CREATE TEMP TABLE operation_test_staff (
    role_slug TEXT PRIMARY KEY,
    staff_id UUID NOT NULL
) ON COMMIT DROP;

-- Test assertion helper.

CREATE FUNCTION pg_temp.check_result(
    p_name TEXT,
    p_passed BOOLEAN
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO operation_test_results
    VALUES (p_name, COALESCE(p_passed, false));
END;
$$;

-- Create synthetic staff.

INSERT INTO operation_test_staff
SELECT role_slug, gen_random_uuid()
FROM unnest(ARRAY[
    'super_admin',
    'academy_manager',
    'services_manager',
    'finance_officer',
    'content_manager'
]) AS role_slug;

INSERT INTO auth.users (
    id, aud, role, email, created_at, updated_at
)
SELECT
    staff_id,
    'authenticated',
    'authenticated',
    staff_id::TEXT || '@example.invalid',
    now(),
    now()
FROM operation_test_staff;

INSERT INTO public.staff_profiles (
    id, full_name, is_active
)
SELECT staff_id, 'Operation Test ' || role_slug, true
FROM operation_test_staff;

INSERT INTO public.staff_roles (
    staff_id, role_id
)
SELECT s.staff_id, r.id
FROM operation_test_staff s
JOIN public.roles r ON r.slug = s.role_slug;

-- Main verification suite.

DO $$
DECLARE
    v_admin UUID;
    v_academy UUID;
    v_services UUID;
    v_finance UUID;
    v_content UUID;

    v_customer UUID;
    v_duplicate UUID;
    v_request UUID;
    v_rejected_request UUID;
    v_cancelled_request UUID;
    v_enquiry UUID;

    v_timestamp TIMESTAMPTZ;
    v_duplicate_timestamp TIMESTAMPTZ;
    v_reference TEXT;
    v_projection JSONB;
    v_suffix TEXT := gen_random_uuid()::TEXT;
    v_name TEXT;
    v_email TEXT;
    v_count BIGINT;
    v_baseline BIGINT;

BEGIN

    SELECT staff_id INTO v_admin
    FROM operation_test_staff
    WHERE role_slug = 'super_admin';

    SELECT staff_id INTO v_academy
    FROM operation_test_staff
    WHERE role_slug = 'academy_manager';

    SELECT staff_id INTO v_services
    FROM operation_test_staff
    WHERE role_slug = 'services_manager';

    SELECT staff_id INTO v_finance
    FROM operation_test_staff
    WHERE role_slug = 'finance_officer';

    SELECT staff_id INTO v_content
    FROM operation_test_staff
    WHERE role_slug = 'content_manager';

    v_name := 'Operation Test ' || v_suffix;
    v_email := v_suffix || '@example.invalid';

    PERFORM set_config(
        'request.jwt.claim.sub',
        v_admin::TEXT,
        true
    );

    PERFORM set_config(
        'request.jwt.claims',
        jsonb_build_object(
            'sub', v_admin,
            'role', 'authenticated'
        )::TEXT,
        true
    );

    -- =============================================
    -- 1. CUSTOMER CREATION
    -- =============================================

    v_baseline := public.count_customers();

    v_customer := public.create_customer(
        p_customer_type => 'individual',
        p_full_name => v_name,
        p_source => 'manual',
        p_email => upper(v_email),
        p_state => 'Kano',
        p_city => 'Kano'
    );

    PERFORM pg_temp.check_result(
        'Customer creation',
        EXISTS (
            SELECT 1 FROM public.customers
            WHERE id = v_customer
            AND full_name = v_name
            AND status = 'prospect'
        )
    );

    PERFORM pg_temp.check_result(
        'Email normalisation',
        EXISTS (
            SELECT 1 FROM public.customers
            WHERE id = v_customer
            AND email = v_email
        )
    );

    SELECT customer_reference, updated_at
    INTO v_reference, v_timestamp
    FROM public.customers
    WHERE id = v_customer;

    PERFORM pg_temp.check_result(
        'Customer reference format',
        v_reference ~ '^BYN-CUS-[0-9]{6,19}$'
    );

    PERFORM pg_temp.check_result(
        'Customer creator attribution',
        EXISTS (
            SELECT 1 FROM public.customers
            WHERE id = v_customer
            AND created_by = v_admin
        )
    );

    PERFORM pg_temp.check_result(
        'Customer count increases',
        public.count_customers() = v_baseline + 1
    );

    -- =============================================
    -- 2. CUSTOMER UPDATE
    -- =============================================

    PERFORM public.update_customer(
        p_customer_id => v_customer,
        p_expected_updated_at => v_timestamp,
        p_customer_type => 'individual',
        p_full_name => v_name,
        p_email => v_email,
        p_state => 'Kano',
        p_city => 'Wudil'
    );

    PERFORM pg_temp.check_result(
        'Customer update',
        EXISTS (
            SELECT 1 FROM public.customers
            WHERE id = v_customer
            AND city = 'Wudil'
            AND updated_by = v_admin
        )
    );

    PERFORM pg_temp.check_result(
        'Customer reference preserved',
        EXISTS (
            SELECT 1 FROM public.customers
            WHERE id = v_customer
            AND customer_reference = v_reference
        )
    );

    BEGIN
        PERFORM public.update_customer(
            p_customer_id => v_customer,
            p_expected_updated_at =>
                v_timestamp - interval '1 day',
            p_customer_type => 'individual',
            p_full_name => v_name,
            p_email => v_email
        );

        PERFORM pg_temp.check_result(
            'Stale customer update rejected', false
        );

    EXCEPTION WHEN serialization_failure THEN
        PERFORM pg_temp.check_result(
            'Stale customer update rejected', true
        );
    END;

    -- =============================================
    -- 3. DUPLICATE DETECTION
    -- =============================================

    PERFORM pg_temp.check_result(
        'Duplicate email detected',
        EXISTS (
            SELECT 1
            FROM public.find_customer_duplicates(
                p_email => v_email
            )
            WHERE customer_id = v_customer
        )
    );

    BEGIN
        PERFORM public.create_customer(
            p_customer_type => 'individual',
            p_full_name => v_name,
            p_source => 'manual',
            p_email => v_email
        );

        PERFORM pg_temp.check_result(
            'Unreviewed duplicate rejected', false
        );

    EXCEPTION WHEN SQLSTATE 'P0001' THEN
        PERFORM pg_temp.check_result(
            'Unreviewed duplicate rejected', true
        );
    END;

    v_duplicate := public.create_customer(
        p_customer_type => 'individual',
        p_full_name => v_name,
        p_source => 'manual',
        p_email => v_email,
        p_duplicate_review_reason =>
            'verified_distinct_individual',
        p_duplicate_review_token => (
            public.get_customer_duplicate_review(
                p_customer_type => 'individual',
                p_full_name => v_name,
                p_email => v_email
            )->>'review_token'
        )
    );

    PERFORM pg_temp.check_result(
        'Reviewed duplicate creation',
        v_duplicate IS NOT NULL
        AND v_duplicate <> v_customer
    );

    -- =============================================
    -- 4. DEPARTMENT MANAGEMENT
    -- =============================================

    PERFORM public.assign_customer_department(
        v_customer, 'academy'
    );

    PERFORM pg_temp.check_result(
        'Department assignment',
        EXISTS (
            SELECT 1
            FROM public.customer_departments
            WHERE customer_id = v_customer
            AND department = 'academy'
            AND is_active
        )
    );

    PERFORM public.deactivate_customer_department(
        v_customer, 'academy'
    );

    PERFORM pg_temp.check_result(
        'Department deactivation',
        EXISTS (
            SELECT 1
            FROM public.customer_departments
            WHERE customer_id = v_customer
            AND department = 'academy'
            AND NOT is_active
            AND deactivated_by = v_admin
            AND deactivated_at IS NOT NULL
        )
    );

    PERFORM public.assign_customer_department(
        v_customer, 'academy'
    );

    PERFORM pg_temp.check_result(
        'Department reactivation',
        EXISTS (
            SELECT 1
            FROM public.customer_departments
            WHERE customer_id = v_customer
            AND department = 'academy'
            AND is_active
            AND deactivated_at IS NULL
            AND deactivated_by IS NULL
        )
    );

    -- =============================================
    -- 5. CUSTOMER LIFECYCLE
    -- =============================================

    SELECT updated_at INTO v_timestamp
    FROM public.customers WHERE id = v_customer;

    PERFORM public.change_customer_status(
        v_customer, 'active', v_timestamp
    );

    PERFORM pg_temp.check_result(
        'Customer activation',
        EXISTS (
            SELECT 1 FROM public.customers
            WHERE id = v_customer AND status = 'active'
        )
    );

    SELECT updated_at INTO v_timestamp
    FROM public.customers WHERE id = v_customer;

    PERFORM public.change_customer_status(
        v_customer, 'inactive', v_timestamp
    );

    PERFORM pg_temp.check_result(
        'Customer inactivation',
        EXISTS (
            SELECT 1 FROM public.customers
            WHERE id = v_customer AND status = 'inactive'
        )
    );

    SELECT updated_at INTO v_timestamp
    FROM public.customers WHERE id = v_customer;

    PERFORM public.archive_customer(
        v_customer,
        v_timestamp,
        'administrative_correction'
    );

    PERFORM pg_temp.check_result(
        'Customer archival',
        EXISTS (
            SELECT 1 FROM public.customers
            WHERE id = v_customer
            AND status = 'archived'
            AND archived_at IS NOT NULL
            AND archived_by = v_admin
        )
    );

    SELECT updated_at INTO v_timestamp
    FROM public.customers WHERE id = v_customer;

    PERFORM public.restore_customer(
        v_customer, v_timestamp
    );

    PERFORM pg_temp.check_result(
        'Customer restoration',
        EXISTS (
            SELECT 1 FROM public.customers
            WHERE id = v_customer
            AND status = 'inactive'
            AND archived_at IS NULL
            AND archived_by IS NULL
        )
    );

    -- =============================================
    -- 6. CONTACT ENQUIRY OPERATIONS
    -- =============================================

    v_enquiry := public.create_manual_enquiry(
        p_full_name => v_name,
        p_category => 'academy',
        p_subject => 'Operation verification',
        p_message => 'Synthetic enquiry for testing.',
        p_source => 'email',
        p_email => v_email
    );

    PERFORM pg_temp.check_result(
        'Manual enquiry creation and routing',
        EXISTS (
            SELECT 1 FROM public.contact_enquiries
            WHERE id = v_enquiry
            AND department = 'academy'
            AND status = 'new'
        )
    );

    SELECT updated_at INTO v_timestamp
    FROM public.contact_enquiries WHERE id = v_enquiry;

    PERFORM public.assign_contact_enquiry(
        v_enquiry, v_academy, v_timestamp
    );

    PERFORM pg_temp.check_result(
        'Enquiry assignment',
        EXISTS (
            SELECT 1 FROM public.contact_enquiries
            WHERE id = v_enquiry
            AND assigned_to = v_academy
            AND status = 'assigned'
        )
    );

    SELECT updated_at INTO v_timestamp
    FROM public.contact_enquiries WHERE id = v_enquiry;

    PERFORM public.link_contact_enquiry_customer(
        v_enquiry, v_duplicate, v_timestamp
    );

    PERFORM pg_temp.check_result(
        'Enquiry customer linking',
        EXISTS (
            SELECT 1 FROM public.contact_enquiries
            WHERE id = v_enquiry
            AND customer_id = v_duplicate
        )
    );

    -- =============================================
    -- 7. CUSTOMER MERGING
    -- =============================================

    PERFORM public.assign_customer_department(
        v_duplicate, 'professional_services'
    );

    SELECT updated_at INTO v_timestamp
    FROM public.customers WHERE id = v_customer;

    SELECT updated_at INTO v_duplicate_timestamp
    FROM public.customers WHERE id = v_duplicate;

    PERFORM public.merge_customers(
        v_customer,
        v_duplicate,
        v_timestamp,
        v_duplicate_timestamp,
        ARRAY['professional_services']::TEXT[],
        'verified_same_individual'
    );

    PERFORM pg_temp.check_result(
        'Merged duplicate archived',
        EXISTS (
            SELECT 1 FROM public.customers
            WHERE id = v_duplicate
            AND status = 'archived'
            AND merged_into_customer_id = v_customer
        )
    );

    PERFORM pg_temp.check_result(
        'Merged department transferred',
        EXISTS (
            SELECT 1 FROM public.customer_departments
            WHERE customer_id = v_customer
            AND department = 'professional_services'
            AND is_active
        )
    );

    PERFORM pg_temp.check_result(
        'Duplicate departments deactivated',
        NOT EXISTS (
            SELECT 1 FROM public.customer_departments
            WHERE customer_id = v_duplicate
            AND is_active
        )
    );

    PERFORM pg_temp.check_result(
        'Merged enquiry transferred',
        EXISTS (
            SELECT 1 FROM public.contact_enquiries
            WHERE id = v_enquiry
            AND customer_id = v_customer
        )
    );

    PERFORM pg_temp.check_result(
        'Primary reference retained after merge',
        EXISTS (
            SELECT 1 FROM public.customers
            WHERE id = v_customer
            AND customer_reference = v_reference
        )
    );

    -- =============================================
    -- 8. REGISTRATION REQUESTS
    -- =============================================

    PERFORM set_config(
        'request.jwt.claim.sub',
        v_academy::TEXT, true
    );

    PERFORM set_config(
        'request.jwt.claims',
        jsonb_build_object(
            'sub', v_academy,
            'role', 'authenticated'
        )::TEXT, true
    );

    v_request := public.submit_customer_registration(
        p_customer_type => 'individual',
        p_full_name => v_name,
        p_source => 'academy',
        p_department => 'academy',
        p_email => v_email
    );

    PERFORM pg_temp.check_result(
        'Departmental registration submitted',
        EXISTS (
            SELECT 1
            FROM public.customer_registration_requests
            WHERE id = v_request
            AND status = 'pending'
            AND requested_by = v_academy
        )
    );

    v_rejected_request :=
        public.submit_customer_registration(
            p_customer_type => 'individual',
            p_full_name => v_name,
            p_source => 'academy',
            p_department => 'academy',
            p_email => v_email
        );

    v_cancelled_request :=
        public.submit_customer_registration(
            p_customer_type => 'individual',
            p_full_name => v_name,
            p_source => 'academy',
            p_department => 'academy',
            p_email => v_email
        );

    SELECT updated_at INTO v_timestamp
    FROM public.customer_registration_requests
    WHERE id = v_cancelled_request;

    PERFORM public.cancel_customer_registration(
        v_cancelled_request, v_timestamp
    );

    PERFORM pg_temp.check_result(
        'Registration cancellation',
        EXISTS (
            SELECT 1
            FROM public.customer_registration_requests
            WHERE id = v_cancelled_request
            AND status = 'cancelled'
        )
    );

    -- Academy manager must not create customers directly.

    BEGIN
        PERFORM public.create_customer(
            p_customer_type => 'individual',
            p_full_name => v_name,
            p_source => 'manual',
            p_email => v_email
        );

        PERFORM pg_temp.check_result(
            'Academy direct creation denied', false
        );

    EXCEPTION WHEN insufficient_privilege THEN
        PERFORM pg_temp.check_result(
            'Academy direct creation denied', true
        );
    END;

    -- Return to Super Administrator identity.

    PERFORM set_config(
        'request.jwt.claim.sub',
        v_admin::TEXT, true
    );

    PERFORM set_config(
        'request.jwt.claims',
        jsonb_build_object(
            'sub', v_admin,
            'role', 'authenticated'
        )::TEXT, true
    );

    SELECT updated_at INTO v_timestamp
    FROM public.customer_registration_requests
    WHERE id = v_request;

    PERFORM public.start_customer_registration_review(
        v_request, v_timestamp
    );

    PERFORM pg_temp.check_result(
        'Registration review started',
        EXISTS (
            SELECT 1
            FROM public.customer_registration_requests
            WHERE id = v_request
            AND status = 'under_review'
            AND reviewed_by = v_admin
        )
    );

    SELECT updated_at INTO v_timestamp
    FROM public.customer_registration_requests
    WHERE id = v_request;

    PERFORM public.approve_customer_registration(
        p_request_id => v_request,
        p_expected_updated_at => v_timestamp,
        p_existing_customer_id => v_customer,
        p_review_notes => 'Verified existing customer.'
    );

    PERFORM pg_temp.check_result(
        'Registration approved',
        EXISTS (
            SELECT 1
            FROM public.customer_registration_requests
            WHERE id = v_request
            AND status = 'approved'
            AND customer_id = v_customer
        )
    );

    SELECT updated_at INTO v_timestamp
    FROM public.customer_registration_requests
    WHERE id = v_rejected_request;

    PERFORM public.start_customer_registration_review(
        v_rejected_request, v_timestamp
    );

    SELECT updated_at INTO v_timestamp
    FROM public.customer_registration_requests
    WHERE id = v_rejected_request;

    PERFORM public.reject_customer_registration(
        v_rejected_request,
        v_timestamp,
        'Synthetic rejection verification.'
    );

    PERFORM pg_temp.check_result(
        'Registration rejection',
        EXISTS (
            SELECT 1
            FROM public.customer_registration_requests
            WHERE id = v_rejected_request
            AND status = 'rejected'
            AND review_notes IS NOT NULL
        )
    );

    -- =============================================
    -- 9. ENQUIRY LIFECYCLE
    -- =============================================

    SELECT updated_at INTO v_timestamp
    FROM public.contact_enquiries WHERE id = v_enquiry;

    PERFORM public.change_contact_enquiry_status(
        v_enquiry, 'in_progress', v_timestamp
    );

    PERFORM pg_temp.check_result(
        'Enquiry in progress',
        EXISTS (
            SELECT 1 FROM public.contact_enquiries
            WHERE id = v_enquiry
            AND status = 'in_progress'
        )
    );

    SELECT updated_at INTO v_timestamp
    FROM public.contact_enquiries WHERE id = v_enquiry;

    PERFORM public.change_contact_enquiry_status(
        v_enquiry,
        'resolved',
        v_timestamp,
        'Synthetic resolution.'
    );

    PERFORM pg_temp.check_result(
        'Enquiry resolution',
        EXISTS (
            SELECT 1 FROM public.contact_enquiries
            WHERE id = v_enquiry
            AND status = 'resolved'
            AND resolved_at IS NOT NULL
            AND resolved_by = v_admin
        )
    );

    SELECT updated_at INTO v_timestamp
    FROM public.contact_enquiries WHERE id = v_enquiry;

    PERFORM public.change_contact_enquiry_status(
        v_enquiry,
        'closed',
        v_timestamp,
        'Synthetic closure.'
    );

    PERFORM pg_temp.check_result(
        'Enquiry closure',
        EXISTS (
            SELECT 1 FROM public.contact_enquiries
            WHERE id = v_enquiry
            AND status = 'closed'
            AND closed_at IS NOT NULL
        )
    );

    SELECT updated_at INTO v_timestamp
    FROM public.contact_enquiries WHERE id = v_enquiry;

    PERFORM public.reopen_contact_enquiry(
        v_enquiry, v_timestamp
    );

    PERFORM pg_temp.check_result(
        'Enquiry reopening',
        EXISTS (
            SELECT 1 FROM public.contact_enquiries
            WHERE id = v_enquiry
            AND status = 'new'
            AND assigned_to IS NULL
            AND resolved_at IS NULL
            AND closed_at IS NULL
        )
    );

    SELECT updated_at INTO v_timestamp
    FROM public.contact_enquiries WHERE id = v_enquiry;

    PERFORM public.transfer_contact_enquiry(
        v_enquiry,
        'professional_services',
        v_timestamp
    );

    PERFORM pg_temp.check_result(
        'Enquiry department transfer',
        EXISTS (
            SELECT 1 FROM public.contact_enquiries
            WHERE id = v_enquiry
            AND department = 'professional_services'
            AND status = 'new'
        )
    );

    -- =============================================
    -- 10. CUSTOMER DIRECTORY
    -- =============================================

    SELECT COUNT(*) INTO v_count
    FROM public.list_customers(
        p_search => v_suffix
    );

    PERFORM pg_temp.check_result(
        'Customer directory search',
        v_count = 2
    );

    SELECT COUNT(*) INTO v_count
    FROM public.list_customers(
        p_search => v_suffix,
        p_status => 'archived'
    );

    PERFORM pg_temp.check_result(
        'Archived customer filtering',
        v_count = 1
    );

    SELECT COUNT(*) INTO v_count
    FROM public.list_customers(
        p_search => v_suffix,
        p_limit => 1
    );

    PERFORM pg_temp.check_result(
        'Customer directory pagination limit',
        v_count = 1
    );

    SELECT COUNT(*) INTO v_count
    FROM public.list_customers(
        p_search => v_suffix,
        p_limit => 1,
        p_offset => 2
    );

    PERFORM pg_temp.check_result(
        'Customer directory pagination offset',
        v_count = 0
    );

    PERFORM pg_temp.check_result(
        'Archived customer excluded from count',
        public.count_customers() = v_baseline + 1
    );

    -- =============================================
    -- 11. DEPARTMENTAL RPC RESTRICTIONS
    -- =============================================

    PERFORM set_config(
        'request.jwt.claim.sub',
        v_academy::TEXT, true
    );

    PERFORM set_config(
        'request.jwt.claims',
        jsonb_build_object(
            'sub', v_academy,
            'role', 'authenticated'
        )::TEXT, true
    );

    SELECT COUNT(*) INTO v_count
    FROM public.list_customers(
        p_search => v_suffix
    );

    PERFORM pg_temp.check_result(
        'Academy directory isolation',
        v_count = 1
    );

    SELECT COUNT(*) INTO v_count
    FROM public.list_contact_enquiries(
        p_search => v_suffix
    );

    PERFORM pg_temp.check_result(
        'Transferred enquiry hidden from Academy',
        v_count = 0
    );

    PERFORM set_config(
        'request.jwt.claim.sub',
        v_services::TEXT, true
    );

    PERFORM set_config(
        'request.jwt.claims',
        jsonb_build_object(
            'sub', v_services,
            'role', 'authenticated'
        )::TEXT, true
    );

    SELECT COUNT(*) INTO v_count
    FROM public.list_contact_enquiries(
        p_search => v_suffix
    );

    PERFORM pg_temp.check_result(
        'Transferred enquiry visible to Services',
        v_count = 1
    );

    SELECT COUNT(*) INTO v_count
    FROM public.list_customer_registration_requests(
        p_request_id => v_request
    );

    PERFORM pg_temp.check_result(
        'Cross-department registration hidden',
        v_count = 0
    );

END;
$$;

-- Consolidated verification results.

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

FROM operation_test_results;

-- Remove all synthetic records and audit entries.

ROLLBACK;
