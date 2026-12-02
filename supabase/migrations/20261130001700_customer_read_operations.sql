BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- Step 20.4.9(G): Controlled Read Operations
-- =====================================================


-- =====================================================
-- 1. CUSTOMER READ AUTHORISATION
-- =====================================================

CREATE FUNCTION private.can_read_customers()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT
        private.is_super_admin()
        OR private.has_role('academy_manager')
        OR private.has_role('services_manager')
        OR private.has_role('expert_coordinator')
        OR private.has_role('finance_officer');
$$;


-- =====================================================
-- 2. CONTROLLED CUSTOMER PROJECTION
-- =====================================================

CREATE FUNCTION private.project_customer(
    p_customer public.customers
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SET search_path = ''
AS $$
BEGIN

    IF NOT private.can_view_customer(p_customer.id) THEN
        RETURN NULL;
    END IF;

    IF private.can_view_customer_full(p_customer.id) THEN

        RETURN jsonb_build_object(
            'id', p_customer.id,
            'customer_reference',
                p_customer.customer_reference,
            'customer_type', p_customer.customer_type,
            'full_name', p_customer.full_name,
            'organisation_name',
                p_customer.organisation_name,
            'email', p_customer.email,
            'phone', p_customer.phone,
            'state', p_customer.state,
            'city', p_customer.city,
            'status', p_customer.status,
            'source', p_customer.source,
            'created_by', p_customer.created_by,
            'updated_by', p_customer.updated_by,
            'created_at', p_customer.created_at,
            'updated_at', p_customer.updated_at,
            'archived_at', p_customer.archived_at,
            'archived_by', p_customer.archived_by,
            'merged_into_customer_id',
                p_customer.merged_into_customer_id,
            'access_level', 'full'
        );

    END IF;

    -- Restricted finance-only projection.

    RETURN jsonb_build_object(
        'id', p_customer.id,
        'customer_reference',
            p_customer.customer_reference,
        'customer_type', p_customer.customer_type,
        'full_name', p_customer.full_name,
        'organisation_name',
            p_customer.organisation_name,
        'email', p_customer.email,
        'phone', p_customer.phone,
        'access_level', 'restricted'
    );

END;
$$;


-- =====================================================
-- 3. CUSTOMER DIRECTORY
-- =====================================================

CREATE FUNCTION public.list_customers(
    p_search TEXT DEFAULT NULL,
    p_status TEXT DEFAULT NULL,
    p_department TEXT DEFAULT NULL,
    p_limit INTEGER DEFAULT 25,
    p_offset INTEGER DEFAULT 0
)
RETURNS SETOF JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_search TEXT;
    v_status TEXT;
    v_department TEXT;
BEGIN

    IF NOT private.can_read_customers() THEN
        RAISE EXCEPTION
            'Customer directory access is not authorised.'
            USING ERRCODE = '42501';
    END IF;

    IF p_limit IS NULL
        OR p_limit NOT BETWEEN 1 AND 100
        OR p_offset IS NULL
        OR p_offset < 0
    THEN
        RAISE EXCEPTION
            'Invalid pagination parameters.'
            USING ERRCODE = '22023';
    END IF;

    v_search := NULLIF(lower(btrim(p_search)), '');
    v_status := NULLIF(lower(btrim(p_status)), '');
    v_department :=
        NULLIF(lower(btrim(p_department)), '');

    IF char_length(v_search) > 150 THEN
        RAISE EXCEPTION
            'Search text is too long.'
            USING ERRCODE = '22023';
    END IF;

    IF v_status IS NOT NULL
        AND v_status NOT IN (
            'prospect',
            'active',
            'inactive',
            'archived'
        )
    THEN
        RAISE EXCEPTION
            'Invalid customer status.'
            USING ERRCODE = '22023';
    END IF;

    IF v_department IS NOT NULL
        AND NOT private.can_access_department(
            v_department
        )
    THEN
        RAISE EXCEPTION
            'Department filter is not authorised.'
            USING ERRCODE = '42501';
    END IF;

    RETURN QUERY

    SELECT private.project_customer(c)

    FROM public.customers AS c

    WHERE private.can_view_customer(c.id)

    AND (
        v_status IS NULL
        OR (
            private.can_view_customer_full(c.id)
            AND c.status = v_status
        )
    )

    AND (
        v_department IS NULL
        OR EXISTS (
            SELECT 1
            FROM public.customer_departments AS cd
            WHERE cd.customer_id = c.id
            AND cd.department = v_department
            AND cd.is_active = true
        )
    )

    AND (
        v_search IS NULL

        OR strpos(
            lower(c.customer_reference),
            v_search
        ) > 0

        OR strpos(
            lower(c.full_name),
            v_search
        ) > 0

        OR strpos(
            lower(COALESCE(c.organisation_name, '')),
            v_search
        ) > 0

        OR strpos(
            lower(COALESCE(c.email, '')),
            v_search
        ) > 0

        OR strpos(
            COALESCE(c.phone, ''),
            v_search
        ) > 0
    )

    ORDER BY
        c.customer_reference DESC,
        c.id

    LIMIT p_limit
    OFFSET p_offset;

END;
$$;


-- =====================================================
-- 4. INDIVIDUAL CUSTOMER DETAILS
-- =====================================================

CREATE FUNCTION public.get_customer_details(
    p_customer_id UUID
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_customer public.customers%ROWTYPE;
    v_result JSONB;
    v_departments JSONB;
BEGIN

    IF NOT private.can_read_customers() THEN
        RAISE EXCEPTION
            'Customer access is not authorised.'
            USING ERRCODE = '42501';
    END IF;

    SELECT *
    INTO v_customer
    FROM public.customers AS c
    WHERE c.id = p_customer_id
    AND private.can_view_customer(c.id);

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Customer record is unavailable.'
            USING ERRCODE = '42501';
    END IF;

    v_result := private.project_customer(v_customer);

    -- Finance-only users do not receive departmental
    -- relationship history.

    IF private.can_view_customer_full(p_customer_id)
    THEN

        SELECT COALESCE(
            jsonb_agg(
                jsonb_build_object(
                    'department', cd.department,
                    'is_active', cd.is_active,
                    'assigned_at', cd.assigned_at,
                    'deactivated_at', cd.deactivated_at,
                    'updated_at', cd.updated_at
                )
                ORDER BY cd.department
            ),
            '[]'::JSONB
        )
        INTO v_departments

        FROM public.customer_departments AS cd

        WHERE cd.customer_id = p_customer_id

        AND (
            private.is_super_admin()
            OR (
                cd.is_active = true
                AND private.can_access_department(
                    cd.department
                )
            )
        );

        v_result := v_result || jsonb_build_object(
            'departments', v_departments
        );

    END IF;

    RETURN v_result;

END;
$$;


-- =====================================================
-- 5. SCOPED CUSTOMER COUNT
-- =====================================================

CREATE FUNCTION public.count_customers()
RETURNS BIGINT
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_count BIGINT;
BEGIN

    IF NOT private.can_read_customers() THEN
        RAISE EXCEPTION
            'Customer count access is not authorised.'
            USING ERRCODE = '42501';
    END IF;

    SELECT COUNT(*)
    INTO v_count
    FROM public.customers AS c

    WHERE private.can_view_customer(c.id)
    AND c.status <> 'archived';

    RETURN v_count;

END;
$$;


-- =====================================================
-- 6. ENQUIRY READ AUTHORISATION
-- =====================================================

CREATE FUNCTION private.can_read_enquiries()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT private.can_read_customers();
$$;


-- =====================================================
-- 7. CONTROLLED ENQUIRY PROJECTION
-- =====================================================

CREATE FUNCTION private.project_contact_enquiry(
    p_enquiry public.contact_enquiries,
    p_include_message BOOLEAN
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SET search_path = ''
AS $$
DECLARE
    v_result JSONB;
BEGIN

    IF NOT private.can_view_enquiry(p_enquiry.id) THEN
        RETURN NULL;
    END IF;

    v_result := jsonb_build_object(
        'id', p_enquiry.id,
        'enquiry_reference',
            p_enquiry.enquiry_reference,
        'full_name', p_enquiry.full_name,
        'email', p_enquiry.email,
        'phone', p_enquiry.phone,
        'category', p_enquiry.category,
        'subject', p_enquiry.subject,
        'source', p_enquiry.source,
        'department', p_enquiry.department,
        'status', p_enquiry.status,
        'assigned_to', p_enquiry.assigned_to,
        'assigned_at', p_enquiry.assigned_at,
        'created_at', p_enquiry.created_at,
        'updated_at', p_enquiry.updated_at,
        'resolved_at', p_enquiry.resolved_at,
        'closed_at', p_enquiry.closed_at
    );

    -- Expose linked customer IDs only when the
    -- caller independently has customer access.

    IF p_enquiry.customer_id IS NOT NULL
        AND private.can_view_customer(
            p_enquiry.customer_id
        )
    THEN

        v_result := v_result || jsonb_build_object(
            'customer_id', p_enquiry.customer_id
        );

    END IF;

    IF p_include_message THEN

        v_result := v_result || jsonb_build_object(
            'message', p_enquiry.message,
            'resolution_summary',
                p_enquiry.resolution_summary
        );

    END IF;

    IF private.is_super_admin() THEN

        v_result := v_result || jsonb_build_object(
            'created_by', p_enquiry.created_by,
            'updated_by', p_enquiry.updated_by,
            'assigned_by', p_enquiry.assigned_by,
            'resolved_by', p_enquiry.resolved_by,
            'closed_by', p_enquiry.closed_by,
            'privacy_acknowledged_at',
                p_enquiry.privacy_acknowledged_at,
            'privacy_notice_version',
                p_enquiry.privacy_notice_version
        );

    END IF;

    RETURN v_result;

END;
$$;


-- =====================================================
-- 8. ENQUIRY DIRECTORY
-- =====================================================

CREATE FUNCTION public.list_contact_enquiries(
    p_search TEXT DEFAULT NULL,
    p_status TEXT DEFAULT NULL,
    p_department TEXT DEFAULT NULL,
    p_limit INTEGER DEFAULT 25,
    p_offset INTEGER DEFAULT 0
)
RETURNS SETOF JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_search TEXT;
    v_status TEXT;
    v_department TEXT;
BEGIN

    IF NOT private.can_read_enquiries() THEN
        RAISE EXCEPTION
            'Enquiry access is not authorised.'
            USING ERRCODE = '42501';
    END IF;

    IF p_limit IS NULL
        OR p_limit NOT BETWEEN 1 AND 100
        OR p_offset IS NULL
        OR p_offset < 0
    THEN
        RAISE EXCEPTION
            'Invalid pagination parameters.'
            USING ERRCODE = '22023';
    END IF;

    v_search := NULLIF(lower(btrim(p_search)), '');
    v_status := NULLIF(lower(btrim(p_status)), '');
    v_department :=
        NULLIF(lower(btrim(p_department)), '');

    IF char_length(v_search) > 150 THEN
        RAISE EXCEPTION
            'Search text is too long.'
            USING ERRCODE = '22023';
    END IF;

    IF v_status IS NOT NULL
        AND v_status NOT IN (
            'new',
            'assigned',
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

    IF v_department IS NOT NULL
        AND NOT private.can_access_department(
            v_department
        )
    THEN
        RAISE EXCEPTION
            'Department filter is not authorised.'
            USING ERRCODE = '42501';
    END IF;

    RETURN QUERY

    SELECT private.project_contact_enquiry(e, false)

    FROM public.contact_enquiries AS e

    WHERE private.can_view_enquiry(e.id)

    AND (
        v_status IS NULL
        OR e.status = v_status
    )

    AND (
        v_department IS NULL
        OR e.department = v_department
    )

    AND (
        v_search IS NULL

        OR strpos(
            lower(e.enquiry_reference),
            v_search
        ) > 0

        OR strpos(
            lower(e.full_name),
            v_search
        ) > 0

        OR strpos(
            lower(e.subject),
            v_search
        ) > 0

        OR strpos(
            lower(COALESCE(e.email, '')),
            v_search
        ) > 0

        OR strpos(
            COALESCE(e.phone, ''),
            v_search
        ) > 0
    )

    ORDER BY e.created_at DESC, e.id

    LIMIT p_limit
    OFFSET p_offset;

END;
$$;


-- =====================================================
-- 9. INDIVIDUAL ENQUIRY DETAILS
-- =====================================================

CREATE FUNCTION public.get_contact_enquiry_details(
    p_enquiry_id UUID
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_enquiry public.contact_enquiries%ROWTYPE;
BEGIN

    IF NOT private.can_read_enquiries() THEN
        RAISE EXCEPTION
            'Enquiry access is not authorised.'
            USING ERRCODE = '42501';
    END IF;

    SELECT *
    INTO v_enquiry
    FROM public.contact_enquiries AS e
    WHERE e.id = p_enquiry_id
    AND private.can_view_enquiry(e.id);

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Enquiry is unavailable.'
            USING ERRCODE = '42501';
    END IF;

    RETURN private.project_contact_enquiry(
        v_enquiry,
        true
    );

END;
$$;


-- =====================================================
-- 10. REGISTRATION REQUEST PROJECTION
-- =====================================================

CREATE FUNCTION private.project_registration_request(
    p_request public.customer_registration_requests
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SET search_path = ''
AS $$
DECLARE
    v_result JSONB;
BEGIN

    IF NOT private.is_super_admin()
        AND NOT private.can_create_department_customer(
            p_request.department
        )
    THEN
        RETURN NULL;
    END IF;

    v_result := jsonb_build_object(
        'id', p_request.id,
        'customer_type', p_request.customer_type,
        'full_name', p_request.full_name,
        'organisation_name',
            p_request.organisation_name,
        'email', p_request.email,
        'phone', p_request.phone,
        'state', p_request.state,
        'city', p_request.city,
        'source', p_request.source,
        'department', p_request.department,
        'status', p_request.status,
        'requested_by', p_request.requested_by,
        'created_at', p_request.created_at,
        'updated_at', p_request.updated_at
    );

    IF p_request.enquiry_id IS NOT NULL
        AND private.can_view_enquiry(
            p_request.enquiry_id
        )
    THEN

        v_result := v_result || jsonb_build_object(
            'enquiry_id', p_request.enquiry_id
        );

    END IF;

    IF p_request.customer_id IS NOT NULL
        AND private.can_view_customer(
            p_request.customer_id
        )
    THEN

        v_result := v_result || jsonb_build_object(
            'customer_id', p_request.customer_id
        );

    END IF;

    IF private.is_super_admin() THEN

        v_result := v_result || jsonb_build_object(
            'reviewed_by', p_request.reviewed_by,
            'reviewed_at', p_request.reviewed_at,
            'review_notes', p_request.review_notes
        );

    END IF;

    RETURN v_result;

END;
$$;


-- =====================================================
-- 11. REGISTRATION REQUEST DIRECTORY
-- =====================================================

CREATE FUNCTION public.list_customer_registration_requests(
    p_status TEXT DEFAULT NULL,
    p_department TEXT DEFAULT NULL,
    p_request_id UUID DEFAULT NULL,
    p_limit INTEGER DEFAULT 25,
    p_offset INTEGER DEFAULT 0
)
RETURNS SETOF JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_status TEXT;
    v_department TEXT;
BEGIN

    IF NOT (
        private.is_super_admin()
        OR private.has_role('academy_manager')
        OR private.has_role('services_manager')
        OR private.has_role('expert_coordinator')
    )
    THEN
        RAISE EXCEPTION
            'Registration request access is not authorised.'
            USING ERRCODE = '42501';
    END IF;

    IF p_limit IS NULL
        OR p_limit NOT BETWEEN 1 AND 100
        OR p_offset IS NULL
        OR p_offset < 0
    THEN
        RAISE EXCEPTION
            'Invalid pagination parameters.'
            USING ERRCODE = '22023';
    END IF;

    v_status := NULLIF(lower(btrim(p_status)), '');
    v_department :=
        NULLIF(lower(btrim(p_department)), '');

    IF v_status IS NOT NULL
        AND v_status NOT IN (
            'pending',
            'under_review',
            'approved',
            'rejected',
            'cancelled'
        )
    THEN
        RAISE EXCEPTION
            'Invalid registration status.'
            USING ERRCODE = '22023';
    END IF;

    IF v_department IS NOT NULL
        AND NOT private.can_create_department_customer(
            v_department
        )
    THEN
        RAISE EXCEPTION
            'Department filter is not authorised.'
            USING ERRCODE = '42501';
    END IF;

    RETURN QUERY

    SELECT private.project_registration_request(r)

    FROM public.customer_registration_requests AS r

    WHERE (
        private.is_super_admin()
        OR private.can_create_department_customer(
            r.department
        )
    )

    AND (
        p_request_id IS NULL
        OR r.id = p_request_id
    )

    AND (
        v_status IS NULL
        OR r.status = v_status
    )

    AND (
        v_department IS NULL
        OR r.department = v_department
    )

    ORDER BY r.created_at DESC, r.id

    LIMIT p_limit
    OFFSET p_offset;

END;
$$;


-- =====================================================
-- 12. PRIVATE FUNCTION PRIVILEGES
-- =====================================================

REVOKE ALL ON FUNCTION
    private.can_read_customers(),
    private.can_read_enquiries(),
    private.project_customer(public.customers),
    private.project_contact_enquiry(
        public.contact_enquiries, BOOLEAN
    ),
    private.project_registration_request(
        public.customer_registration_requests
    )
FROM PUBLIC, anon, authenticated, service_role;


-- =====================================================
-- 13. PUBLIC RPC PRIVILEGES
-- =====================================================

REVOKE ALL ON FUNCTION
    public.list_customers(
        TEXT, TEXT, TEXT, INTEGER, INTEGER
    ),
    public.get_customer_details(UUID),
    public.count_customers(),
    public.list_contact_enquiries(
        TEXT, TEXT, TEXT, INTEGER, INTEGER
    ),
    public.get_contact_enquiry_details(UUID),
    public.list_customer_registration_requests(
        TEXT, TEXT, UUID, INTEGER, INTEGER
    )
FROM PUBLIC, anon, authenticated, service_role;


GRANT EXECUTE ON FUNCTION
    public.list_customers(
        TEXT, TEXT, TEXT, INTEGER, INTEGER
    ),
    public.get_customer_details(UUID),
    public.count_customers(),
    public.list_contact_enquiries(
        TEXT, TEXT, TEXT, INTEGER, INTEGER
    ),
    public.get_contact_enquiry_details(UUID),
    public.list_customer_registration_requests(
        TEXT, TEXT, UUID, INTEGER, INTEGER
    )
TO authenticated;


-- =====================================================
-- 14. DOCUMENTATION
-- =====================================================

COMMENT ON FUNCTION public.list_customers(
    TEXT, TEXT, TEXT, INTEGER, INTEGER
)
IS 'Returns paginated customer records using role-sensitive data projections.';

COMMENT ON FUNCTION public.get_customer_details(UUID)
IS 'Returns an authorised customer profile with permitted departmental relationships.';

COMMENT ON FUNCTION public.count_customers()
IS 'Counts non-archived customers within the caller authorised scope.';

COMMENT ON FUNCTION public.list_contact_enquiries(
    TEXT, TEXT, TEXT, INTEGER, INTEGER
)
IS 'Returns a paginated departmental enquiry directory.';

COMMENT ON FUNCTION
    public.get_contact_enquiry_details(UUID)
IS 'Returns an authorised enquiry with its message and resolution information.';

COMMENT ON FUNCTION
    public.list_customer_registration_requests(
        TEXT, TEXT, UUID, INTEGER, INTEGER
    )
IS 'Returns authorised registration requests with administrative review information restricted to super administrators.';

COMMIT;