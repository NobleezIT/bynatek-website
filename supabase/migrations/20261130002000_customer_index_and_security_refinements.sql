BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- Step 20.4.10(G2): Customer Index and Security Refinements
-- =====================================================


-- =====================================================
-- 1. CORRECT NORMALISATION INDEXES
-- =====================================================

DROP INDEX public.customers_normalised_name_idx;

CREATE INDEX customers_normalised_name_idx
ON public.customers (
    private.normalise_customer_text(full_name)
);


DROP INDEX public.customers_normalised_organisation_idx;

CREATE INDEX customers_normalised_organisation_idx
ON public.customers (
    private.normalise_customer_text(organisation_name)
)
WHERE organisation_name IS NOT NULL;


-- =====================================================
-- 2. NUMERIC CUSTOMER REFERENCE INDEX
-- =====================================================

CREATE INDEX customers_reference_number_idx
ON public.customers (
    (substring(customer_reference FROM 9)::NUMERIC) DESC,
    id
);


-- =====================================================
-- 3. CORRECT CUSTOMER DIRECTORY ORDERING
-- =====================================================

CREATE OR REPLACE FUNCTION public.list_customers(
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
        substring(c.customer_reference FROM 9)::NUMERIC DESC,
        c.id

    LIMIT p_limit
    OFFSET p_offset;

END;
$$;


-- =====================================================
-- 4. PRESERVE DIRECTORY EXECUTION SECURITY
-- =====================================================

REVOKE ALL ON FUNCTION public.list_customers(
    TEXT,
    TEXT,
    TEXT,
    INTEGER,
    INTEGER
)
FROM PUBLIC,
     anon,
     authenticated,
     service_role,
     bynatek_enquiry_gateway;

GRANT EXECUTE ON FUNCTION public.list_customers(
    TEXT,
    TEXT,
    TEXT,
    INTEGER,
    INTEGER
)
TO authenticated;


-- =====================================================
-- 5. RESTRICT TIMESTAMP FUNCTION EXECUTION
-- =====================================================

REVOKE EXECUTE ON FUNCTION public.set_updated_at()
FROM PUBLIC,
     anon,
     authenticated,
     bynatek_enquiry_gateway;


-- =====================================================
-- 6. DOCUMENTATION
-- =====================================================

COMMENT ON INDEX public.customers_normalised_name_idx
IS 'Customer name index aligned with the canonical customer text normalisation function.';

COMMENT ON INDEX public.customers_normalised_organisation_idx
IS 'Organisation name index aligned with canonical customer text normalisation.';

COMMENT ON INDEX public.customers_reference_number_idx
IS 'Supports numeric customer reference ordering regardless of reference length.';

COMMENT ON FUNCTION public.list_customers(
    TEXT,
    TEXT,
    TEXT,
    INTEGER,
    INTEGER
)
IS 'Permission-scoped customer directory with restricted projections, filtering, pagination and numeric reference ordering.';

COMMIT;