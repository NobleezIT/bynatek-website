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

-- =====================================================
-- STEP 20.4.10(E): AUDIT INTEGRITY VERIFICATION
-- =====================================================

DO $$
DECLARE
    v_admin UUID;
    v_academy UUID;
    v_customer UUID;
    v_action TEXT;
    v_expected_entity TEXT;
    v_before BIGINT;
    v_after BIGINT;
    v_marker TEXT := gen_random_uuid()::TEXT;

BEGIN

    SELECT staff_id INTO v_admin
    FROM operation_test_staff
    WHERE role_slug = 'super_admin';

    SELECT staff_id INTO v_academy
    FROM operation_test_staff
    WHERE role_slug = 'academy_manager';

    -- =============================================
    -- 1. VERIFY ALL APPROVED AUDIT ACTIONS
    -- =============================================

    FOR v_action, v_expected_entity IN

        SELECT *
        FROM (
            VALUES
                ('CUSTOMER_CREATED', 'customer'),
                ('CUSTOMER_UPDATED', 'customer'),
                ('CUSTOMER_ARCHIVED', 'customer'),
                ('CUSTOMER_RESTORED', 'customer'),
                ('CUSTOMER_MERGED', 'customer'),

                ('CUSTOMER_DEPARTMENT_ASSIGNED',
                    'customer_department'),
                ('CUSTOMER_DEPARTMENT_DEACTIVATED',
                    'customer_department'),
                ('CUSTOMER_DEPARTMENT_REACTIVATED',
                    'customer_department'),

                ('REGISTRATION_REQUEST_CREATED',
                    'customer_registration_request'),
                ('REGISTRATION_REQUEST_REVIEW_STARTED',
                    'customer_registration_request'),
                ('REGISTRATION_REQUEST_APPROVED',
                    'customer_registration_request'),
                ('REGISTRATION_REQUEST_REJECTED',
                    'customer_registration_request'),
                ('REGISTRATION_REQUEST_CANCELLED',
                    'customer_registration_request'),

                ('ENQUIRY_CREATED', 'contact_enquiry'),
                ('ENQUIRY_ASSIGNED', 'contact_enquiry'),
                ('ENQUIRY_TRANSFERRED', 'contact_enquiry'),
                ('ENQUIRY_STATUS_CHANGED', 'contact_enquiry'),
                ('ENQUIRY_CUSTOMER_LINKED', 'contact_enquiry'),
                ('ENQUIRY_RESOLVED', 'contact_enquiry'),
                ('ENQUIRY_CLOSED', 'contact_enquiry'),
                ('ENQUIRY_REOPENED', 'contact_enquiry')

        ) AS expected(action_name, entity_name)

    LOOP

        PERFORM pg_temp.check_result(
            'Audit action: ' || v_action,
            EXISTS (
                SELECT 1
                FROM public.audit_logs
                WHERE action = v_action
                AND entity_type = v_expected_entity
                AND entity_id IS NOT NULL
                AND actor_id IN (
                    SELECT staff_id
                    FROM operation_test_staff
                )
            )
        );

    END LOOP;


    -- =============================================
    -- 2. ACTOR ATTRIBUTION
    -- =============================================

    PERFORM pg_temp.check_result(
        'Audit: customer creation actor',
        EXISTS (
            SELECT 1
            FROM public.audit_logs
            WHERE action = 'CUSTOMER_CREATED'
            AND actor_id = v_admin
        )
    );

    PERFORM pg_temp.check_result(
        'Audit: registration submission actor',
        EXISTS (
            SELECT 1
            FROM public.audit_logs
            WHERE action = 'REGISTRATION_REQUEST_CREATED'
            AND actor_id = v_academy
        )
    );

    PERFORM pg_temp.check_result(
        'Audit: registration approval actor',
        EXISTS (
            SELECT 1
            FROM public.audit_logs
            WHERE action = 'REGISTRATION_REQUEST_APPROVED'
            AND actor_id = v_admin
        )
    );

    PERFORM pg_temp.check_result(
        'Audit: registration cancellation actor',
        EXISTS (
            SELECT 1
            FROM public.audit_logs
            WHERE action = 'REGISTRATION_REQUEST_CANCELLED'
            AND actor_id = v_academy
        )
    );

    PERFORM pg_temp.check_result(
        'Audit: customer merge actor',
        EXISTS (
            SELECT 1
            FROM public.audit_logs
            WHERE action = 'CUSTOMER_MERGED'
            AND actor_id = v_admin
        )
    );


    -- =============================================
    -- 3. ENTITY REFERENTIAL INTEGRITY
    -- =============================================

    PERFORM pg_temp.check_result(
        'Audit: customer entity references',
        NOT EXISTS (
            SELECT 1
            FROM public.audit_logs a
            WHERE a.actor_id IN (
                SELECT staff_id FROM operation_test_staff
            )
            AND a.entity_type IN (
                'customer',
                'customer_department'
            )
            AND NOT EXISTS (
                SELECT 1 FROM public.customers c
                WHERE c.id = a.entity_id
            )
        )
    );

    PERFORM pg_temp.check_result(
        'Audit: registration entity references',
        NOT EXISTS (
            SELECT 1
            FROM public.audit_logs a
            WHERE a.actor_id IN (
                SELECT staff_id FROM operation_test_staff
            )
            AND a.entity_type =
                'customer_registration_request'
            AND NOT EXISTS (
                SELECT 1
                FROM public.customer_registration_requests r
                WHERE r.id = a.entity_id
            )
        )
    );

    PERFORM pg_temp.check_result(
        'Audit: enquiry entity references',
        NOT EXISTS (
            SELECT 1
            FROM public.audit_logs a
            WHERE a.actor_id IN (
                SELECT staff_id FROM operation_test_staff
            )
            AND a.entity_type = 'contact_enquiry'
            AND NOT EXISTS (
                SELECT 1 FROM public.contact_enquiries e
                WHERE e.id = a.entity_id
            )
        )
    );


    -- =============================================
    -- 4. AUDIT METADATA AND PRIVACY
    -- =============================================

    PERFORM pg_temp.check_result(
        'Audit: metadata is structured JSON',
        NOT EXISTS (
            SELECT 1 FROM public.audit_logs
            WHERE actor_id IN (
                SELECT staff_id FROM operation_test_staff
            )
            AND (
                details IS NULL
                OR jsonb_typeof(details) <> 'object'
            )
        )
    );

    PERFORM pg_temp.check_result(
        'Audit: metadata size limit',
        NOT EXISTS (
            SELECT 1 FROM public.audit_logs
            WHERE actor_id IN (
                SELECT staff_id FROM operation_test_staff
            )
            AND octet_length(details::TEXT) > 8192
        )
    );

    PERFORM pg_temp.check_result(
        'Audit: no synthetic email addresses',
        NOT EXISTS (
            SELECT 1 FROM public.audit_logs
            WHERE actor_id IN (
                SELECT staff_id FROM operation_test_staff
            )
            AND details::TEXT ILIKE '%@example.invalid%'
        )
    );

    PERFORM pg_temp.check_result(
        'Audit: no synthetic customer names',
        NOT EXISTS (
            SELECT 1 FROM public.audit_logs
            WHERE actor_id IN (
                SELECT staff_id FROM operation_test_staff
            )
            AND details::TEXT ILIKE '%Operation Test %'
        )
    );

    PERFORM pg_temp.check_result(
        'Audit: no raw enquiry messages',
        NOT EXISTS (
            SELECT 1 FROM public.audit_logs
            WHERE actor_id IN (
                SELECT staff_id FROM operation_test_staff
            )
            AND details::TEXT ILIKE
                '%Synthetic enquiry for testing.%'
        )
    );

    PERFORM pg_temp.check_result(
        'Audit: no raw review notes',
        NOT EXISTS (
            SELECT 1 FROM public.audit_logs
            WHERE actor_id IN (
                SELECT staff_id FROM operation_test_staff
            )
            AND (
                details::TEXT ILIKE
                    '%Verified existing customer.%'
                OR details::TEXT ILIKE
                    '%Synthetic rejection verification.%'
            )
        )
    );

    PERFORM pg_temp.check_result(
        'Audit: no raw resolution summaries',
        NOT EXISTS (
            SELECT 1 FROM public.audit_logs
            WHERE actor_id IN (
                SELECT staff_id FROM operation_test_staff
            )
            AND (
                details::TEXT ILIKE '%Synthetic resolution.%'
                OR details::TEXT ILIKE '%Synthetic closure.%'
            )
        )
    );


    -- =============================================
    -- 5. PRIVATE AUDIT WRITER VALIDATION
    -- =============================================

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

    SELECT id INTO v_customer
    FROM public.customers
    WHERE created_by = v_admin
    LIMIT 1;


    BEGIN

        PERFORM private.write_audit_log(
            'INVALID_ACTION',
            'customer',
            v_customer,
            '{}'::JSONB
        );

        PERFORM pg_temp.check_result(
            'Audit writer: invalid action rejected', false
        );

    EXCEPTION WHEN invalid_parameter_value THEN

        PERFORM pg_temp.check_result(
            'Audit writer: invalid action rejected', true
        );

    END;


    BEGIN

        PERFORM private.write_audit_log(
            'CUSTOMER_CREATED',
            'contact_enquiry',
            v_customer,
            '{}'::JSONB
        );

        PERFORM pg_temp.check_result(
            'Audit writer: entity mismatch rejected', false
        );

    EXCEPTION WHEN invalid_parameter_value THEN

        PERFORM pg_temp.check_result(
            'Audit writer: entity mismatch rejected', true
        );

    END;


    BEGIN

        PERFORM private.write_audit_log(
            'CUSTOMER_CREATED',
            'customer',
            NULL,
            '{}'::JSONB
        );

        PERFORM pg_temp.check_result(
            'Audit writer: null entity rejected', false
        );

    EXCEPTION WHEN invalid_parameter_value THEN

        PERFORM pg_temp.check_result(
            'Audit writer: null entity rejected', true
        );

    END;


    BEGIN

        PERFORM private.write_audit_log(
            'CUSTOMER_CREATED',
            'customer',
            v_customer,
            '[]'::JSONB
        );

        PERFORM pg_temp.check_result(
            'Audit writer: non-object metadata rejected',
            false
        );

    EXCEPTION WHEN invalid_parameter_value THEN

        PERFORM pg_temp.check_result(
            'Audit writer: non-object metadata rejected',
            true
        );

    END;


    BEGIN

        PERFORM private.write_audit_log(
            'CUSTOMER_CREATED',
            'customer',
            v_customer,
            jsonb_build_object(
                'oversized', repeat('x', 9000)
            )
        );

        PERFORM pg_temp.check_result(
            'Audit writer: oversized metadata rejected',
            false
        );

    EXCEPTION WHEN invalid_parameter_value THEN

        PERFORM pg_temp.check_result(
            'Audit writer: oversized metadata rejected',
            true
        );

    END;


    -- =============================================
    -- 6. TRANSACTION ATOMICITY
    -- =============================================

    SELECT COUNT(*) INTO v_before
    FROM public.audit_logs
    WHERE actor_id = v_admin;

    BEGIN

        PERFORM public.create_customer(
            p_customer_type => 'individual',
            p_full_name => 'Atomicity Test ' || v_marker,
            p_source => 'manual',
            p_email => v_marker || '@example.invalid'
        );

        -- Deliberately roll back this subtransaction.

        RAISE EXCEPTION
            'Intentional audit atomicity rollback'
            USING ERRCODE = 'P7777';

    EXCEPTION WHEN SQLSTATE 'P7777' THEN

        NULL;

    END;

    SELECT COUNT(*) INTO v_after
    FROM public.audit_logs
    WHERE actor_id = v_admin;

    PERFORM pg_temp.check_result(
        'Audit atomicity: audit entry rolled back',
        v_before = v_after
    );

    PERFORM pg_temp.check_result(
        'Audit atomicity: customer record rolled back',
        NOT EXISTS (
            SELECT 1 FROM public.customers
            WHERE email =
                v_marker || '@example.invalid'
        )
    );


    -- =============================================
    -- 7. DIRECT ACCESS PRIVILEGES
    -- =============================================

    PERFORM pg_temp.check_result(
        'Audit: authenticated insert prohibited',
        NOT has_table_privilege(
            'authenticated', 'public.audit_logs', 'INSERT'
        )
        AND NOT has_any_column_privilege(
            'authenticated', 'public.audit_logs', 'INSERT'
        )
    );

    PERFORM pg_temp.check_result(
        'Audit: authenticated update prohibited',
        NOT has_table_privilege(
            'authenticated', 'public.audit_logs', 'UPDATE'
        )
        AND NOT has_any_column_privilege(
            'authenticated', 'public.audit_logs', 'UPDATE'
        )
    );

    PERFORM pg_temp.check_result(
        'Audit: authenticated delete prohibited',
        NOT has_table_privilege(
            'authenticated', 'public.audit_logs', 'DELETE'
        )
    );

    PERFORM pg_temp.check_result(
        'Audit: authenticated truncate prohibited',
        NOT has_table_privilege(
            'authenticated', 'public.audit_logs', 'TRUNCATE'
        )
    );

    PERFORM pg_temp.check_result(
        'Audit: authenticated writer execution prohibited',
        NOT has_function_privilege(
            'authenticated',
            'private.write_audit_log(text,text,uuid,jsonb)',
            'EXECUTE'
        )
    );

    PERFORM pg_temp.check_result(
        'Audit: anonymous writer execution prohibited',
        NOT has_function_privilege(
            'anon',
            'private.write_audit_log(text,text,uuid,jsonb)',
            'EXECUTE'
        )
    );

    PERFORM pg_temp.check_result(
        'Audit: gateway staff writer execution prohibited',
        NOT has_function_privilege(
            'bynatek_enquiry_gateway',
            'private.write_audit_log(text,text,uuid,jsonb)',
            'EXECUTE'
        )
    );

END;
$$;


-- =====================================================
-- 8. ACTUAL AUDIT READ ISOLATION UNDER RLS
-- =====================================================

GRANT SELECT ON operation_test_staff TO authenticated;

GRANT INSERT ON operation_test_results TO authenticated;

SET LOCAL ROLE authenticated;

DO $$
DECLARE
    v_staff RECORD;
    v_visible BIGINT;

BEGIN

    FOR v_staff IN
        SELECT * FROM operation_test_staff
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

        SELECT COUNT(*) INTO v_visible
        FROM public.audit_logs
        WHERE actor_id IN (
            SELECT staff_id FROM operation_test_staff
        );

        INSERT INTO operation_test_results
        VALUES (
            'Audit RLS: ' || v_staff.role_slug,
            CASE
                WHEN v_staff.role_slug = 'super_admin'
                    THEN v_visible > 0
                ELSE v_visible = 0
            END
        );

    END LOOP;

END;
$$;

RESET ROLE;
-- Additional corrective regression checks. All fixtures roll back.
DO $$
DECLARE
 a uuid; academy uuid; finance uuid; content uuid;
 marker text := gen_random_uuid()::text;
 nm text; em text; c uuid; target uuid; req uuid; approved uuid;
 ts timestamptz; token text; snap jsonb; refs text[]; i integer;
BEGIN
 SELECT staff_id INTO a FROM operation_test_staff WHERE role_slug='super_admin';
 SELECT staff_id INTO academy FROM operation_test_staff WHERE role_slug='academy_manager';
 SELECT staff_id INTO finance FROM operation_test_staff WHERE role_slug='finance_officer';
 SELECT staff_id INTO content FROM operation_test_staff WHERE role_slug='content_manager';
 PERFORM set_config('request.jwt.claim.sub',a::text,true);
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',a,'role','authenticated')::text,true);
 nm := 'Regression '||marker; em := marker||'@example.invalid';
 c := public.create_customer('individual',nm,'manual',p_email=>em);
 target := public.create_customer('individual','Target '||marker,'manual',p_email=>'target-'||em);
 SELECT updated_at INTO ts FROM public.customers WHERE id=target;
 token := public.get_customer_duplicate_review('individual',nm,p_email=>em,p_exclude_customer_id=>target)->>'review_token';
 BEGIN
  PERFORM public.update_customer(target,ts,'individual',nm,p_email=>em,p_duplicate_review_reason=>'verified_shared_contact');
  PERFORM pg_temp.check_result('Update without review token denied',false);
 EXCEPTION WHEN SQLSTATE 'P0001' THEN
  PERFORM pg_temp.check_result('Update without review token denied',true);
 END;
 PERFORM public.update_customer(target,ts,'individual',nm,p_email=>em,p_duplicate_review_reason=>'verified_shared_contact',p_duplicate_review_token=>token);
 PERFORM pg_temp.check_result('Reviewed identity update succeeds',EXISTS(SELECT 1 FROM public.customers WHERE id=target AND email=em));
 PERFORM public.assign_customer_department(c,'academy');
 PERFORM set_config('request.jwt.claim.sub',academy::text,true);
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',academy,'role','authenticated')::text,true);
 req := public.submit_customer_registration('individual',nm,'academy','academy',p_email=>em);
 PERFORM set_config('request.jwt.claim.sub',a::text,true);
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',a,'role','authenticated')::text,true);
 SELECT updated_at INTO ts FROM public.customer_registration_requests WHERE id=req;
 PERFORM public.start_customer_registration_review(req,ts);
 SELECT updated_at INTO ts FROM public.customer_registration_requests WHERE id=req;
 token := public.get_customer_duplicate_review('individual',nm,p_email=>em)->>'review_token';
 BEGIN
  PERFORM public.approve_customer_registration(req,ts,p_review_notes=>'Synthetic review',p_duplicate_review_reason=>'verified_shared_contact');
  PERFORM pg_temp.check_result('New registration without token denied',false);
 EXCEPTION WHEN SQLSTATE 'P0001' THEN
  PERFORM pg_temp.check_result('New registration without token denied',true);
 END;
 approved := public.approve_customer_registration(req,ts,p_review_notes=>'Synthetic review',p_duplicate_review_reason=>'verified_shared_contact',p_duplicate_review_token=>token);
 PERFORM pg_temp.check_result('Reviewed registration creates customer',approved NOT IN(c,target) AND EXISTS(SELECT 1 FROM public.customer_registration_requests WHERE id=req AND status='approved' AND customer_id=approved));
 -- Privileged fixture insertion is intentional, not an application write path.
 INSERT INTO public.customers(customer_type,full_name,email,source,created_by,updated_by)
 SELECT 'individual',nm,em,'manual',a,a FROM generate_series(1,51);
 snap := public.get_customer_duplicate_review('individual',nm,p_email=>em);
 PERFORM pg_temp.check_result('All 54 duplicate candidates returned',(snap->>'match_count')::int=54 AND jsonb_array_length(snap->'candidates')=54);
 -- Explicit boundary references avoid changing the sequence with setval.
 IF EXISTS(SELECT 1 FROM public.customers WHERE customer_reference IN ('BYN-CUS-999999','BYN-CUS-1000000')) THEN
  RAISE EXCEPTION 'Boundary fixture references already exist; stop and adapt test';
 END IF;
 INSERT INTO public.customers(customer_reference,customer_type,full_name,email,source,created_by,updated_by,updated_at)
 VALUES ('BYN-CUS-999999','individual','Boundary '||marker,'boundary1-'||em,'manual',a,a,now()-interval '1 day'),
 ('BYN-CUS-1000000','individual','Boundary '||marker,'boundary2-'||em,'manual',a,a,now()-interval '1 day');
 SELECT array_agg(x->>'customer_reference' ORDER BY ord) INTO refs FROM public.list_customers(p_search=>'Boundary '||marker) WITH ORDINALITY AS t(x,ord);
 PERFORM pg_temp.check_result('Numeric reference boundary ordering',refs=ARRAY['BYN-CUS-1000000','BYN-CUS-999999']);
 UPDATE public.customers SET city='Kano' WHERE email='boundary1-'||em;
 PERFORM pg_temp.check_result('Timestamp trigger updates old timestamp',EXISTS(SELECT 1 FROM public.customers WHERE email='boundary1-'||em AND updated_at=now()));
 -- Save fixture identifiers for actual authenticated-role checks below.
 PERFORM set_config('bynatek_test.marker',marker,true);
 PERFORM set_config('bynatek_test.customer',c::text,true);
END;
$$;
SET LOCAL ROLE authenticated;
DO $$
DECLARE s record; n bigint; marker text:=current_setting('bynatek_test.marker');
BEGIN
 FOR s IN SELECT * FROM operation_test_staff WHERE role_slug IN ('academy_manager','services_manager','finance_officer','content_manager') LOOP
  PERFORM set_config('request.jwt.claim.sub',s.staff_id::text,true);
  PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',s.staff_id,'role','authenticated')::text,true);
  BEGIN
   PERFORM public.get_customer_duplicate_review('individual','Regression '||marker);
   INSERT INTO operation_test_results VALUES ('Review denied: '||s.role_slug,false);
  EXCEPTION WHEN insufficient_privilege THEN
   INSERT INTO operation_test_results VALUES ('Review denied: '||s.role_slug,true);
  END;
  IF s.role_slug IN ('academy_manager','services_manager') THEN
   SELECT count(*) INTO n FROM public.find_customer_duplicates(p_email=>marker||'@example.invalid');
   INSERT INTO operation_test_results VALUES ('Scoped duplicate search: '||s.role_slug,n=CASE WHEN s.role_slug='academy_manager' THEN 2 ELSE 0 END);
  END IF;
 END LOOP;
END;
$$;
RESET ROLE;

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
