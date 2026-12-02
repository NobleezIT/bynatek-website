BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- Step 20.4.9(E): Customer Registration Operations
-- =====================================================


-- =====================================================
-- 1. SUBMIT REGISTRATION REQUEST
-- =====================================================

CREATE FUNCTION public.submit_customer_registration(
    p_customer_type TEXT,
    p_full_name TEXT,
    p_source TEXT,
    p_department TEXT,
    p_organisation_name TEXT DEFAULT NULL,
    p_email TEXT DEFAULT NULL,
    p_phone TEXT DEFAULT NULL,
    p_state TEXT DEFAULT NULL,
    p_city TEXT DEFAULT NULL,
    p_enquiry_id UUID DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_request_id UUID;
    v_department TEXT;
    v_actor_id UUID;
BEGIN

    v_department := lower(btrim(p_department));

    IF NOT private.can_create_department_customer(
        v_department
    ) THEN
        RAISE EXCEPTION
            'Registration submission is not authorised.'
            USING ERRCODE = '42501';
    END IF;

    v_actor_id := auth.uid();


    -- Validate optional enquiry association.

    IF p_enquiry_id IS NOT NULL THEN

        PERFORM e.id
        FROM public.contact_enquiries AS e
        WHERE e.id = p_enquiry_id
        AND e.department = v_department
        AND private.can_view_enquiry(e.id)
        FOR UPDATE;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Enquiry is unavailable for this department.'
                USING ERRCODE = '42501';
        END IF;

    END IF;


    INSERT INTO public.customer_registration_requests (
        customer_type,
        full_name,
        organisation_name,
        email,
        phone,
        state,
        city,
        source,
        department,
        enquiry_id,
        status,
        requested_by
    )
    VALUES (
        lower(btrim(p_customer_type)),
        btrim(p_full_name),
        NULLIF(btrim(p_organisation_name), ''),
        NULLIF(lower(btrim(p_email)), ''),
        private.normalise_customer_phone(p_phone),
        NULLIF(btrim(p_state), ''),
        NULLIF(btrim(p_city), ''),
        lower(btrim(p_source)),
        v_department,
        p_enquiry_id,
        'pending',
        v_actor_id
    )
    RETURNING id INTO v_request_id;


    PERFORM private.write_audit_log(
        'REGISTRATION_REQUEST_CREATED',
        'customer_registration_request',
        v_request_id,
        jsonb_build_object(
            'department', v_department,
            'status', 'pending',
            'enquiry_id', p_enquiry_id
        )
    );

    RETURN v_request_id;

END;
$$;


-- =====================================================
-- 2. START REGISTRATION REVIEW
-- =====================================================

CREATE FUNCTION public.start_customer_registration_review(
    p_request_id UUID,
    p_expected_updated_at TIMESTAMPTZ
)
RETURNS UUID
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_request public.customer_registration_requests%ROWTYPE;
BEGIN

    IF NOT private.is_super_admin() THEN
        RAISE EXCEPTION
            'Registration review is not authorised.'
            USING ERRCODE = '42501';
    END IF;


    SELECT *
    INTO v_request
    FROM public.customer_registration_requests
    WHERE id = p_request_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Registration request not found.'
            USING ERRCODE = 'P0002';
    END IF;


    IF p_expected_updated_at IS NULL
        OR v_request.updated_at
            IS DISTINCT FROM p_expected_updated_at
    THEN
        RAISE EXCEPTION
            'Registration request has changed. Reload it.'
            USING ERRCODE = '40001';
    END IF;


    IF v_request.status <> 'pending' THEN
        RAISE EXCEPTION
            'Only pending requests can enter review.'
            USING ERRCODE = '22023';
    END IF;


    UPDATE public.customer_registration_requests
    SET
        status = 'under_review',
        reviewed_by = auth.uid(),
        reviewed_at = now()
    WHERE id = p_request_id;


    PERFORM private.write_audit_log(
        'REGISTRATION_REQUEST_REVIEW_STARTED',
        'customer_registration_request',
        p_request_id,
        jsonb_build_object(
            'previous_status', 'pending',
            'new_status', 'under_review'
        )
    );

    RETURN p_request_id;

END;
$$;


-- =====================================================
-- 3. APPROVE REGISTRATION REQUEST
-- =====================================================

CREATE FUNCTION public.approve_customer_registration(
    p_request_id UUID,
    p_expected_updated_at TIMESTAMPTZ,
    p_existing_customer_id UUID DEFAULT NULL,
    p_review_notes TEXT DEFAULT NULL,
    p_duplicate_review_reason TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_request public.customer_registration_requests%ROWTYPE;
    v_customer public.customers%ROWTYPE;

    v_customer_id UUID;
    v_approval_method TEXT;
    v_actor_id UUID;
BEGIN

    IF NOT private.is_super_admin() THEN
        RAISE EXCEPTION
            'Registration approval is not authorised.'
            USING ERRCODE = '42501';
    END IF;

    v_actor_id := auth.uid();


    -- Coordinate with customer creation,
    -- identity updates and merging.

    PERFORM pg_advisory_xact_lock(20261130, 20);


    SELECT *
    INTO v_request
    FROM public.customer_registration_requests
    WHERE id = p_request_id
    FOR UPDATE;


    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Registration request not found.'
            USING ERRCODE = 'P0002';
    END IF;


    IF p_expected_updated_at IS NULL
        OR v_request.updated_at
            IS DISTINCT FROM p_expected_updated_at
    THEN
        RAISE EXCEPTION
            'Registration request has changed. Reload it.'
            USING ERRCODE = '40001';
    END IF;


    IF v_request.status <> 'under_review' THEN
        RAISE EXCEPTION
            'Only requests under review can be approved.'
            USING ERRCODE = '22023';
    END IF;


    -- Require a recorded administrative review.

    IF NULLIF(btrim(p_review_notes), '') IS NULL THEN
        RAISE EXCEPTION
            'Registration approval notes are required.'
            USING ERRCODE = '22023';
    END IF;


    -- Option A: Create a new customer.

    IF p_existing_customer_id IS NULL THEN

        v_customer_id := public.create_customer(
            v_request.customer_type,
            v_request.full_name,
            v_request.source,
            v_request.organisation_name,
            v_request.email,
            v_request.phone,
            v_request.state,
            v_request.city,
            p_duplicate_review_reason
        );

        v_approval_method := 'new_customer';


    -- Option B: Link a verified existing customer.

    ELSE

        SELECT *
        INTO v_customer
        FROM public.customers
        WHERE id = p_existing_customer_id
        FOR UPDATE;


        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Existing customer not found.'
                USING ERRCODE = 'P0002';
        END IF;


        IF v_customer.status = 'archived'
            OR v_customer.merged_into_customer_id
                IS NOT NULL
        THEN
            RAISE EXCEPTION
                'Archived or merged customers cannot be linked.'
                USING ERRCODE = '22023';
        END IF;


        IF v_customer.customer_type
            IS DISTINCT FROM v_request.customer_type
        THEN
            RAISE EXCEPTION
                'Customer types do not match.'
                USING ERRCODE = '22023';
        END IF;


        v_customer_id := v_customer.id;
        v_approval_method := 'existing_customer';

    END IF;


    -- Establish the approved departmental relationship.

    PERFORM public.assign_customer_department(
        v_customer_id,
        v_request.department
    );


    -- Complete the registration request.

    UPDATE public.customer_registration_requests
    SET
        status = 'approved',
        customer_id = v_customer_id,
        reviewed_by = v_actor_id,
        reviewed_at = now(),
        review_notes = btrim(p_review_notes)
    WHERE id = p_request_id;


    PERFORM private.write_audit_log(
        'REGISTRATION_REQUEST_APPROVED',
        'customer_registration_request',
        p_request_id,
        jsonb_build_object(
            'customer_id', v_customer_id,
            'department', v_request.department,
            'approval_method', v_approval_method,
            'previous_status', 'under_review',
            'new_status', 'approved'
        )
    );

    RETURN v_customer_id;

END;
$$;


-- =====================================================
-- 4. REJECT REGISTRATION REQUEST
-- =====================================================

CREATE FUNCTION public.reject_customer_registration(
    p_request_id UUID,
    p_expected_updated_at TIMESTAMPTZ,
    p_review_notes TEXT
)
RETURNS UUID
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_request public.customer_registration_requests%ROWTYPE;
BEGIN

    IF NOT private.is_super_admin() THEN
        RAISE EXCEPTION
            'Registration rejection is not authorised.'
            USING ERRCODE = '42501';
    END IF;


    IF NULLIF(btrim(p_review_notes), '') IS NULL THEN
        RAISE EXCEPTION
            'A rejection explanation is required.'
            USING ERRCODE = '22023';
    END IF;


    SELECT *
    INTO v_request
    FROM public.customer_registration_requests
    WHERE id = p_request_id
    FOR UPDATE;


    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Registration request not found.'
            USING ERRCODE = 'P0002';
    END IF;


    IF p_expected_updated_at IS NULL
        OR v_request.updated_at
            IS DISTINCT FROM p_expected_updated_at
    THEN
        RAISE EXCEPTION
            'Registration request has changed. Reload it.'
            USING ERRCODE = '40001';
    END IF;


    IF v_request.status <> 'under_review' THEN
        RAISE EXCEPTION
            'Only requests under review can be rejected.'
            USING ERRCODE = '22023';
    END IF;


    UPDATE public.customer_registration_requests
    SET
        status = 'rejected',
        reviewed_by = auth.uid(),
        reviewed_at = now(),
        review_notes = btrim(p_review_notes)
    WHERE id = p_request_id;


    PERFORM private.write_audit_log(
        'REGISTRATION_REQUEST_REJECTED',
        'customer_registration_request',
        p_request_id,
        jsonb_build_object(
            'department', v_request.department,
            'previous_status', 'under_review',
            'new_status', 'rejected'
        )
    );

    RETURN p_request_id;

END;
$$;


-- =====================================================
-- 5. CANCEL REGISTRATION REQUEST
-- =====================================================

CREATE FUNCTION public.cancel_customer_registration(
    p_request_id UUID,
    p_expected_updated_at TIMESTAMPTZ
)
RETURNS UUID
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_request public.customer_registration_requests%ROWTYPE;
BEGIN

    IF NOT private.is_active_staff() THEN
        RAISE EXCEPTION
            'Registration cancellation is not authorised.'
            USING ERRCODE = '42501';
    END IF;


    SELECT *
    INTO v_request
    FROM public.customer_registration_requests
    WHERE id = p_request_id
    AND (
        private.is_super_admin()
        OR (
            requested_by = auth.uid()
            AND private.can_create_department_customer(
                department
            )
        )
    )
    FOR UPDATE;


    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Registration request is unavailable.'
            USING ERRCODE = '42501';
    END IF;


    IF p_expected_updated_at IS NULL
        OR v_request.updated_at
            IS DISTINCT FROM p_expected_updated_at
    THEN
        RAISE EXCEPTION
            'Registration request has changed. Reload it.'
            USING ERRCODE = '40001';
    END IF;


    -- Requesting staff may cancel pending requests.
    -- Super administrators may also cancel requests
    -- that have entered review.

    IF v_request.status <> 'pending'
        AND NOT (
            private.is_super_admin()
            AND v_request.status = 'under_review'
        )
    THEN
        RAISE EXCEPTION
            'This registration request cannot be cancelled.'
            USING ERRCODE = '22023';
    END IF;


    UPDATE public.customer_registration_requests
    SET status = 'cancelled'
    WHERE id = p_request_id;


    PERFORM private.write_audit_log(
        'REGISTRATION_REQUEST_CANCELLED',
        'customer_registration_request',
        p_request_id,
        jsonb_build_object(
            'department', v_request.department,
            'previous_status', v_request.status,
            'new_status', 'cancelled'
        )
    );

    RETURN p_request_id;

END;
$$;


-- =====================================================
-- 6. FUNCTION EXECUTION PRIVILEGES
-- =====================================================

REVOKE ALL ON FUNCTION
    public.submit_customer_registration(
        TEXT, TEXT, TEXT, TEXT, TEXT,
        TEXT, TEXT, TEXT, TEXT, UUID
    )
FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION
    public.start_customer_registration_review(
        UUID, TIMESTAMPTZ
    )
FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION
    public.approve_customer_registration(
        UUID, TIMESTAMPTZ, UUID, TEXT, TEXT
    )
FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION
    public.reject_customer_registration(
        UUID, TIMESTAMPTZ, TEXT
    )
FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION
    public.cancel_customer_registration(
        UUID, TIMESTAMPTZ
    )
FROM PUBLIC, anon, authenticated, service_role;


GRANT EXECUTE ON FUNCTION
    public.submit_customer_registration(
        TEXT, TEXT, TEXT, TEXT, TEXT,
        TEXT, TEXT, TEXT, TEXT, UUID
    )
TO authenticated;

GRANT EXECUTE ON FUNCTION
    public.start_customer_registration_review(
        UUID, TIMESTAMPTZ
    )
TO authenticated;

GRANT EXECUTE ON FUNCTION
    public.approve_customer_registration(
        UUID, TIMESTAMPTZ, UUID, TEXT, TEXT
    )
TO authenticated;

GRANT EXECUTE ON FUNCTION
    public.reject_customer_registration(
        UUID, TIMESTAMPTZ, TEXT
    )
TO authenticated;

GRANT EXECUTE ON FUNCTION
    public.cancel_customer_registration(
        UUID, TIMESTAMPTZ
    )
TO authenticated;


-- =====================================================
-- 7. DOCUMENTATION
-- =====================================================

COMMENT ON FUNCTION
    public.submit_customer_registration(
        TEXT, TEXT, TEXT, TEXT, TEXT,
        TEXT, TEXT, TEXT, TEXT, UUID
    )
IS 'Submits a departmental customer registration request without directly creating a customer.';

COMMENT ON FUNCTION
    public.start_customer_registration_review(
        UUID, TIMESTAMPTZ
    )
IS 'Allows a super administrator to begin reviewing a pending registration request.';

COMMENT ON FUNCTION
    public.approve_customer_registration(
        UUID, TIMESTAMPTZ, UUID, TEXT, TEXT
    )
IS 'Approves a registration by creating or linking a customer and establishing departmental access transactionally.';

COMMENT ON FUNCTION
    public.reject_customer_registration(
        UUID, TIMESTAMPTZ, TEXT
    )
IS 'Rejects a reviewed registration request with an administrative explanation.';

COMMENT ON FUNCTION
    public.cancel_customer_registration(
        UUID, TIMESTAMPTZ
    )
IS 'Cancels an eligible registration request without deleting its history.';

COMMIT;