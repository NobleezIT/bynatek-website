BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- Step 20.4.9(F): Contact Enquiry Management
-- =====================================================


-- =====================================================
-- 1. CATEGORY-TO-DEPARTMENT ROUTING
-- =====================================================

CREATE FUNCTION private.enquiry_category_department(
    p_category TEXT
)
RETURNS TEXT
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $$
    SELECT CASE lower(btrim(p_category))
        WHEN 'academy'
            THEN 'academy'
        WHEN 'professional_services'
            THEN 'professional_services'
        WHEN 'cac_registration'
            THEN 'professional_services'
        WHEN 'it_solutions'
            THEN 'it_solutions'
        WHEN 'find_an_expert'
            THEN 'find_an_expert'
        WHEN 'finance'
            THEN 'finance'
        ELSE NULL
    END;
$$;


-- =====================================================
-- 2. CREATE MANUAL CONTACT ENQUIRY
-- =====================================================

CREATE FUNCTION public.create_manual_enquiry(
    p_full_name TEXT,
    p_category TEXT,
    p_subject TEXT,
    p_message TEXT,
    p_source TEXT,
    p_email TEXT DEFAULT NULL,
    p_phone TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_enquiry_id UUID;
    v_enquiry_reference TEXT;
    v_category TEXT;
    v_department TEXT;
    v_source TEXT;
    v_actor_id UUID;
BEGIN

    IF NOT private.is_active_staff() THEN
        RAISE EXCEPTION
            'Enquiry creation is not authorised.'
            USING ERRCODE = '42501';
    END IF;

    v_actor_id := auth.uid();
    v_category := lower(btrim(p_category));
    v_source := lower(btrim(p_source));

    IF v_category IS NULL
        OR v_category NOT IN (
            'general',
            'academy',
            'professional_services',
            'cac_registration',
            'it_solutions',
            'find_an_expert',
            'finance',
            'partnership',
            'other'
        )
    THEN
        RAISE EXCEPTION
            'Invalid enquiry category.'
            USING ERRCODE = '22023';
    END IF;

    IF v_source IS NULL
        OR v_source NOT IN (
            'whatsapp',
            'phone',
            'email',
            'walk_in',
            'other'
        )
    THEN
        RAISE EXCEPTION
            'Invalid manual enquiry source.'
            USING ERRCODE = '22023';
    END IF;

    v_department :=
        private.enquiry_category_department(v_category);

    IF NOT private.is_super_admin()
        AND NOT COALESCE(
            private.can_access_department(v_department),
            false
        )
    THEN
        RAISE EXCEPTION
            'Enquiry creation is not authorised for this department.'
            USING ERRCODE = '42501';
    END IF;

    INSERT INTO public.contact_enquiries (
        full_name,
        email,
        phone,
        category,
        subject,
        message,
        source,
        department,
        status,
        created_by,
        updated_by
    )
    VALUES (
        btrim(p_full_name),
        NULLIF(lower(btrim(p_email)), ''),
        private.normalise_customer_phone(p_phone),
        v_category,
        btrim(p_subject),
        btrim(p_message),
        v_source,
        v_department,
        'new',
        v_actor_id,
        v_actor_id
    )
    RETURNING
        id,
        enquiry_reference
    INTO
        v_enquiry_id,
        v_enquiry_reference;

    PERFORM private.write_audit_log(
        'ENQUIRY_CREATED',
        'contact_enquiry',
        v_enquiry_id,
        jsonb_build_object(
            'enquiry_reference', v_enquiry_reference,
            'category', v_category,
            'department', v_department,
            'source', v_source,
            'status', 'new'
        )
    );

    RETURN v_enquiry_id;

END;
$$;


-- =====================================================
-- 3. ASSIGN OR REASSIGN AN ENQUIRY
-- =====================================================

CREATE FUNCTION public.assign_contact_enquiry(
    p_enquiry_id UUID,
    p_staff_id UUID,
    p_expected_updated_at TIMESTAMPTZ
)
RETURNS UUID
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_enquiry public.contact_enquiries%ROWTYPE;
    v_staff_authorised BOOLEAN;
    v_new_status TEXT;
BEGIN

    IF NOT private.is_super_admin() THEN
        RAISE EXCEPTION
            'Enquiry assignment is not authorised.'
            USING ERRCODE = '42501';
    END IF;

    SELECT *
    INTO v_enquiry
    FROM public.contact_enquiries
    WHERE id = p_enquiry_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Enquiry not found.'
            USING ERRCODE = 'P0002';
    END IF;

    IF p_expected_updated_at IS NULL
        OR v_enquiry.updated_at
            IS DISTINCT FROM p_expected_updated_at
    THEN
        RAISE EXCEPTION
            'Enquiry has changed. Reload it.'
            USING ERRCODE = '40001';
    END IF;

    IF v_enquiry.status IN ('resolved', 'closed') THEN
        RAISE EXCEPTION
            'Resolved or closed enquiries cannot be assigned.'
            USING ERRCODE = '22023';
    END IF;


    -- Verify the target staff member is active and
    -- has a role appropriate for the enquiry department.

    SELECT EXISTS (
        SELECT 1
        FROM public.staff_profiles AS sp

        JOIN public.staff_roles AS sr
            ON sr.staff_id = sp.id

        JOIN public.roles AS r
            ON r.id = sr.role_id

        WHERE sp.id = p_staff_id
        AND sp.is_active = true
        AND (
            r.slug = 'super_admin'

            OR (
                v_enquiry.department = 'academy'
                AND r.slug = 'academy_manager'
            )

            OR (
                v_enquiry.department IN (
                    'professional_services',
                    'it_solutions'
                )
                AND r.slug = 'services_manager'
            )

            OR (
                v_enquiry.department = 'find_an_expert'
                AND r.slug = 'expert_coordinator'
            )

            OR (
                v_enquiry.department = 'finance'
                AND r.slug = 'finance_officer'
            )
        )
    )
    INTO v_staff_authorised;

    IF NOT v_staff_authorised THEN
        RAISE EXCEPTION
            'Selected staff member is not eligible for this enquiry.'
            USING ERRCODE = '22023';
    END IF;

    IF v_enquiry.assigned_to = p_staff_id
        AND v_enquiry.status <> 'new'
    THEN
        RETURN p_enquiry_id;
    END IF;

    v_new_status := CASE
        WHEN v_enquiry.status = 'new'
            THEN 'assigned'
        ELSE v_enquiry.status
    END;

    UPDATE public.contact_enquiries
    SET
        assigned_to = p_staff_id,
        assigned_by = auth.uid(),
        assigned_at = now(),
        status = v_new_status,
        updated_by = auth.uid()
    WHERE id = p_enquiry_id;

    PERFORM private.write_audit_log(
        'ENQUIRY_ASSIGNED',
        'contact_enquiry',
        p_enquiry_id,
        jsonb_build_object(
            'enquiry_reference',
                v_enquiry.enquiry_reference,
            'previous_assignee',
                v_enquiry.assigned_to,
            'new_assignee',
                p_staff_id,
            'department',
                v_enquiry.department,
            'previous_status',
                v_enquiry.status,
            'new_status',
                v_new_status
        )
    );

    RETURN p_enquiry_id;

END;
$$;


-- =====================================================
-- 4. TRANSFER ENQUIRY BETWEEN DEPARTMENTS
-- =====================================================

CREATE FUNCTION public.transfer_contact_enquiry(
    p_enquiry_id UUID,
    p_department TEXT,
    p_expected_updated_at TIMESTAMPTZ
)
RETURNS UUID
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_enquiry public.contact_enquiries%ROWTYPE;
    v_department TEXT;
BEGIN

    IF NOT private.is_super_admin() THEN
        RAISE EXCEPTION
            'Enquiry transfer is not authorised.'
            USING ERRCODE = '42501';
    END IF;

    v_department :=
        NULLIF(lower(btrim(p_department)), '');

    IF v_department IS NOT NULL
        AND v_department NOT IN (
            'academy',
            'professional_services',
            'it_solutions',
            'find_an_expert',
            'finance'
        )
    THEN
        RAISE EXCEPTION
            'Invalid target department.'
            USING ERRCODE = '22023';
    END IF;

    SELECT *
    INTO v_enquiry
    FROM public.contact_enquiries
    WHERE id = p_enquiry_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Enquiry not found.'
            USING ERRCODE = 'P0002';
    END IF;

    IF p_expected_updated_at IS NULL
        OR v_enquiry.updated_at
            IS DISTINCT FROM p_expected_updated_at
    THEN
        RAISE EXCEPTION
            'Enquiry has changed. Reload it.'
            USING ERRCODE = '40001';
    END IF;

    IF v_enquiry.status IN ('resolved', 'closed') THEN
        RAISE EXCEPTION
            'Resolved or closed enquiries cannot be transferred.'
            USING ERRCODE = '22023';
    END IF;

    IF v_enquiry.department
        IS NOT DISTINCT FROM v_department
    THEN
        RETURN p_enquiry_id;
    END IF;


    -- Reset individual assignment so the former
    -- assignee does not retain responsibility.

    UPDATE public.contact_enquiries
    SET
        department = v_department,
        assigned_to = NULL,
        assigned_by = NULL,
        assigned_at = NULL,
        status = 'new',
        updated_by = auth.uid()
    WHERE id = p_enquiry_id;

    PERFORM private.write_audit_log(
        'ENQUIRY_TRANSFERRED',
        'contact_enquiry',
        p_enquiry_id,
        jsonb_build_object(
            'enquiry_reference',
                v_enquiry.enquiry_reference,
            'previous_department',
                v_enquiry.department,
            'new_department',
                v_department,
            'previous_assignee',
                v_enquiry.assigned_to,
            'previous_status',
                v_enquiry.status,
            'new_status',
                'new'
        )
    );

    RETURN p_enquiry_id;

END;
$$;


-- =====================================================
-- 5. LINK ENQUIRY TO VERIFIED CUSTOMER
-- =====================================================

CREATE FUNCTION public.link_contact_enquiry_customer(
    p_enquiry_id UUID,
    p_customer_id UUID,
    p_expected_updated_at TIMESTAMPTZ
)
RETURNS UUID
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_enquiry public.contact_enquiries%ROWTYPE;
    v_customer public.customers%ROWTYPE;
BEGIN

    IF NOT private.is_super_admin() THEN
        RAISE EXCEPTION
            'Customer linking is not authorised.'
            USING ERRCODE = '42501';
    END IF;


    -- Coordinate with customer merging and
    -- registration approval operations.

    PERFORM pg_advisory_xact_lock(20261130, 20);

    SELECT *
    INTO v_customer
    FROM public.customers
    WHERE id = p_customer_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Customer not found.'
            USING ERRCODE = 'P0002';
    END IF;

    IF v_customer.status = 'archived'
        OR v_customer.merged_into_customer_id IS NOT NULL
    THEN
        RAISE EXCEPTION
            'Archived or merged customers cannot be linked.'
            USING ERRCODE = '22023';
    END IF;

    SELECT *
    INTO v_enquiry
    FROM public.contact_enquiries
    WHERE id = p_enquiry_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Enquiry not found.'
            USING ERRCODE = 'P0002';
    END IF;

    IF p_expected_updated_at IS NULL
        OR v_enquiry.updated_at
            IS DISTINCT FROM p_expected_updated_at
    THEN
        RAISE EXCEPTION
            'Enquiry has changed. Reload it.'
            USING ERRCODE = '40001';
    END IF;

    IF v_enquiry.customer_id = p_customer_id THEN
        RETURN p_enquiry_id;
    END IF;

    UPDATE public.contact_enquiries
    SET
        customer_id = p_customer_id,
        updated_by = auth.uid()
    WHERE id = p_enquiry_id;

    PERFORM private.write_audit_log(
        'ENQUIRY_CUSTOMER_LINKED',
        'contact_enquiry',
        p_enquiry_id,
        jsonb_build_object(
            'enquiry_reference',
                v_enquiry.enquiry_reference,
            'previous_customer_id',
                v_enquiry.customer_id,
            'new_customer_id',
                p_customer_id
        )
    );

    RETURN p_enquiry_id;

END;
$$;


-- =====================================================
-- 6. MANAGE ENQUIRY STATUS
-- =====================================================

CREATE FUNCTION public.change_contact_enquiry_status(
    p_enquiry_id UUID,
    p_status TEXT,
    p_expected_updated_at TIMESTAMPTZ,
    p_resolution_summary TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_enquiry public.contact_enquiries%ROWTYPE;
    v_status TEXT;
    v_summary TEXT;
    v_action TEXT;
    v_allowed BOOLEAN;
    v_actor_id UUID;
BEGIN

    IF NOT private.is_active_staff() THEN
        RAISE EXCEPTION
            'Enquiry management is not authorised.'
            USING ERRCODE = '42501';
    END IF;

    v_actor_id := auth.uid();
    v_status := lower(btrim(p_status));
    v_summary := NULLIF(btrim(p_resolution_summary), '');

    SELECT *
    INTO v_enquiry
    FROM public.contact_enquiries AS e
    WHERE e.id = p_enquiry_id
    AND private.can_view_enquiry(e.id)
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Enquiry is unavailable.'
            USING ERRCODE = '42501';
    END IF;


    -- Recheck current department after obtaining the lock.

    IF NOT private.is_super_admin()
        AND NOT COALESCE(
            private.can_access_department(
                v_enquiry.department
            ),
            false
        )
    THEN
        RAISE EXCEPTION
            'Enquiry management is not authorised.'
            USING ERRCODE = '42501';
    END IF;

    IF p_expected_updated_at IS NULL
        OR v_enquiry.updated_at
            IS DISTINCT FROM p_expected_updated_at
    THEN
        RAISE EXCEPTION
            'Enquiry has changed. Reload it.'
            USING ERRCODE = '40001';
    END IF;

    IF v_status IS NULL
        OR v_status NOT IN (
            'in_progress',
            'awaiting_customer',
            'resolved',
            'closed'
        )
    THEN
        RAISE EXCEPTION
            'Invalid enquiry status.'
            USING ERRCODE = '22023';
    END IF;

    IF v_enquiry.status = v_status THEN
        RETURN p_enquiry_id;
    END IF;


    -- Enforce the approved status transitions.

    v_allowed := CASE v_enquiry.status

        WHEN 'new' THEN
            v_status = 'closed'

        WHEN 'assigned' THEN
            v_status IN (
                'in_progress',
                'closed'
            )

        WHEN 'in_progress' THEN
            v_status IN (
                'awaiting_customer',
                'resolved',
                'closed'
            )

        WHEN 'awaiting_customer' THEN
            v_status IN (
                'in_progress',
                'resolved',
                'closed'
            )

        WHEN 'resolved' THEN
            v_status IN (
                'in_progress',
                'closed'
            )

        ELSE false

    END;

    IF NOT v_allowed THEN
        RAISE EXCEPTION
            'This enquiry status transition is not allowed.'
            USING ERRCODE = '22023';
    END IF;


    -- Resolution and closure require an explanation.

    IF v_status IN ('resolved', 'closed')
        AND v_summary IS NULL
    THEN
        RAISE EXCEPTION
            'A resolution or closure summary is required.'
            USING ERRCODE = '22023';
    END IF;


    IF v_status = 'resolved' THEN

        UPDATE public.contact_enquiries
        SET
            status = 'resolved',
            resolution_summary = v_summary,
            resolved_at = now(),
            resolved_by = v_actor_id,
            closed_at = NULL,
            closed_by = NULL,
            updated_by = v_actor_id
        WHERE id = p_enquiry_id;

        v_action := 'ENQUIRY_RESOLVED';


    ELSIF v_status = 'closed' THEN

        UPDATE public.contact_enquiries
        SET
            status = 'closed',
            resolution_summary = v_summary,
            closed_at = now(),
            closed_by = v_actor_id,
            updated_by = v_actor_id
        WHERE id = p_enquiry_id;

        v_action := 'ENQUIRY_CLOSED';


    ELSE

        UPDATE public.contact_enquiries
        SET
            status = v_status,
            resolution_summary = NULL,
            resolved_at = NULL,
            resolved_by = NULL,
            closed_at = NULL,
            closed_by = NULL,
            updated_by = v_actor_id
        WHERE id = p_enquiry_id;

        v_action := 'ENQUIRY_STATUS_CHANGED';

    END IF;

    PERFORM private.write_audit_log(
        v_action,
        'contact_enquiry',
        p_enquiry_id,
        jsonb_build_object(
            'enquiry_reference',
                v_enquiry.enquiry_reference,
            'department',
                v_enquiry.department,
            'previous_status',
                v_enquiry.status,
            'new_status',
                v_status
        )
    );

    RETURN p_enquiry_id;

END;
$$;


-- =====================================================
-- 7. REOPEN CLOSED ENQUIRY
-- =====================================================

CREATE FUNCTION public.reopen_contact_enquiry(
    p_enquiry_id UUID,
    p_expected_updated_at TIMESTAMPTZ
)
RETURNS UUID
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_enquiry public.contact_enquiries%ROWTYPE;
BEGIN

    IF NOT private.is_super_admin() THEN
        RAISE EXCEPTION
            'Enquiry reopening is not authorised.'
            USING ERRCODE = '42501';
    END IF;

    SELECT *
    INTO v_enquiry
    FROM public.contact_enquiries
    WHERE id = p_enquiry_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Enquiry not found.'
            USING ERRCODE = 'P0002';
    END IF;

    IF p_expected_updated_at IS NULL
        OR v_enquiry.updated_at
            IS DISTINCT FROM p_expected_updated_at
    THEN
        RAISE EXCEPTION
            'Enquiry has changed. Reload it.'
            USING ERRCODE = '40001';
    END IF;

    IF v_enquiry.status <> 'closed' THEN
        RAISE EXCEPTION
            'Only closed enquiries can be reopened.'
            USING ERRCODE = '22023';
    END IF;

    UPDATE public.contact_enquiries
    SET
        status = 'new',
        assigned_to = NULL,
        assigned_by = NULL,
        assigned_at = NULL,
        resolution_summary = NULL,
        resolved_at = NULL,
        resolved_by = NULL,
        closed_at = NULL,
        closed_by = NULL,
        updated_by = auth.uid()
    WHERE id = p_enquiry_id;

    PERFORM private.write_audit_log(
        'ENQUIRY_REOPENED',
        'contact_enquiry',
        p_enquiry_id,
        jsonb_build_object(
            'enquiry_reference',
                v_enquiry.enquiry_reference,
            'department',
                v_enquiry.department,
            'previous_status',
                'closed',
            'new_status',
                'new',
            'previous_assignee',
                v_enquiry.assigned_to
        )
    );

    RETURN p_enquiry_id;

END;
$$;


-- =====================================================
-- 8. FUNCTION EXECUTION PRIVILEGES
-- =====================================================

REVOKE ALL ON FUNCTION
    private.enquiry_category_department(TEXT)
FROM PUBLIC, anon, authenticated, service_role;


REVOKE ALL ON FUNCTION
    public.create_manual_enquiry(
        TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT
    )
FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION
    public.assign_contact_enquiry(
        UUID, UUID, TIMESTAMPTZ
    )
FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION
    public.transfer_contact_enquiry(
        UUID, TEXT, TIMESTAMPTZ
    )
FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION
    public.link_contact_enquiry_customer(
        UUID, UUID, TIMESTAMPTZ
    )
FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION
    public.change_contact_enquiry_status(
        UUID, TEXT, TIMESTAMPTZ, TEXT
    )
FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION
    public.reopen_contact_enquiry(
        UUID, TIMESTAMPTZ
    )
FROM PUBLIC, anon, authenticated, service_role;


GRANT EXECUTE ON FUNCTION
    public.create_manual_enquiry(
        TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT
    )
TO authenticated;

GRANT EXECUTE ON FUNCTION
    public.assign_contact_enquiry(
        UUID, UUID, TIMESTAMPTZ
    )
TO authenticated;

GRANT EXECUTE ON FUNCTION
    public.transfer_contact_enquiry(
        UUID, TEXT, TIMESTAMPTZ
    )
TO authenticated;

GRANT EXECUTE ON FUNCTION
    public.link_contact_enquiry_customer(
        UUID, UUID, TIMESTAMPTZ
    )
TO authenticated;

GRANT EXECUTE ON FUNCTION
    public.change_contact_enquiry_status(
        UUID, TEXT, TIMESTAMPTZ, TEXT
    )
TO authenticated;

GRANT EXECUTE ON FUNCTION
    public.reopen_contact_enquiry(
        UUID, TIMESTAMPTZ
    )
TO authenticated;


-- =====================================================
-- 9. DOCUMENTATION
-- =====================================================

COMMENT ON FUNCTION
    private.enquiry_category_department(TEXT)
IS 'Maps approved enquiry categories to their responsible departments.';

COMMENT ON FUNCTION
    public.create_manual_enquiry(
        TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT
    )
IS 'Creates an authorised manual contact enquiry with controlled departmental routing.';

COMMENT ON FUNCTION
    public.assign_contact_enquiry(
        UUID, UUID, TIMESTAMPTZ
    )
IS 'Assigns an enquiry to an eligible active staff member.';

COMMENT ON FUNCTION
    public.transfer_contact_enquiry(
        UUID, TEXT, TIMESTAMPTZ
    )
IS 'Transfers an enquiry between departments and resets individual assignment.';

COMMENT ON FUNCTION
    public.link_contact_enquiry_customer(
        UUID, UUID, TIMESTAMPTZ
    )
IS 'Links an enquiry to a manually verified customer without automatically granting departmental customer access.';

COMMENT ON FUNCTION
    public.change_contact_enquiry_status(
        UUID, TEXT, TIMESTAMPTZ, TEXT
    )
IS 'Enforces authorised enquiry lifecycle transitions and transactional audit logging.';

COMMENT ON FUNCTION
    public.reopen_contact_enquiry(
        UUID, TIMESTAMPTZ
    )
IS 'Allows a super administrator to reopen a closed enquiry and reset its assignment.';

COMMIT;