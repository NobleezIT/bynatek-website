BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- Step 20.4.9(D2.3): Mandatory Duplicate Review
-- =====================================================


-- =====================================================
-- 1. PROTECT EXISTING CUSTOMER OPERATIONS
-- =====================================================

ALTER FUNCTION public.create_customer(
    TEXT, TEXT, TEXT, TEXT,
    TEXT, TEXT, TEXT, TEXT
)
SET SCHEMA private;

ALTER FUNCTION private.create_customer(
    TEXT, TEXT, TEXT, TEXT,
    TEXT, TEXT, TEXT, TEXT
)
RENAME TO create_customer_internal;


ALTER FUNCTION public.update_customer(
    UUID, TIMESTAMPTZ,
    TEXT, TEXT, TEXT, TEXT,
    TEXT, TEXT, TEXT
)
SET SCHEMA private;

ALTER FUNCTION private.update_customer(
    UUID, TIMESTAMPTZ,
    TEXT, TEXT, TEXT, TEXT,
    TEXT, TEXT, TEXT
)
RENAME TO update_customer_internal;


REVOKE ALL ON FUNCTION private.create_customer_internal(
    TEXT, TEXT, TEXT, TEXT,
    TEXT, TEXT, TEXT, TEXT
)
FROM PUBLIC, anon, authenticated, service_role;


REVOKE ALL ON FUNCTION private.update_customer_internal(
    UUID, TIMESTAMPTZ,
    TEXT, TEXT, TEXT, TEXT,
    TEXT, TEXT, TEXT
)
FROM PUBLIC, anon, authenticated, service_role;


-- =====================================================
-- 2. MANDATORY DUPLICATE REVIEW
-- =====================================================

CREATE FUNCTION private.require_duplicate_review(
    p_full_name TEXT,
    p_email TEXT,
    p_phone TEXT,
    p_organisation_name TEXT,
    p_exclude_customer_id UUID,
    p_duplicate_review_reason TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
VOLATILE
SET search_path = ''
AS $$
DECLARE
    v_full_name TEXT;
    v_email TEXT;
    v_phone TEXT;
    v_organisation_name TEXT;
    v_reason TEXT;
    v_match_count BIGINT;
BEGIN

    IF NOT private.is_super_admin() THEN
        RAISE EXCEPTION
            'Duplicate review is not authorised.'
            USING ERRCODE = '42501';
    END IF;


    -- Coordinate customer identity operations
    -- with the existing merge operation.

    PERFORM pg_advisory_xact_lock(20261130, 20);


    -- Normalise identifying information.

    v_full_name :=
        private.normalise_customer_text(p_full_name);

    v_email :=
        NULLIF(lower(btrim(p_email)), '');

    v_phone :=
        private.normalise_customer_phone(p_phone);

    v_organisation_name :=
        private.normalise_customer_text(
            p_organisation_name
        );

    v_reason :=
        NULLIF(
            lower(btrim(p_duplicate_review_reason)),
            ''
        );


    -- Validate any supplied review reason.

    IF v_reason IS NOT NULL
        AND v_reason NOT IN (
            'verified_distinct_individual',
            'verified_distinct_organisation',
            'verified_shared_contact',
            'verified_name_collision'
        )
    THEN
        RAISE EXCEPTION
            'Invalid duplicate review reason.'
            USING ERRCODE = '22023';
    END IF;


    -- Check every matching customer.
    -- Unlike the search interface, this check has
    -- no 50-record result limit.

    SELECT COUNT(*)
    INTO v_match_count
    FROM public.customers AS c

    WHERE (
        p_exclude_customer_id IS NULL
        OR c.id <> p_exclude_customer_id
    )

    AND (
        (
            v_email IS NOT NULL
            AND c.email = v_email
        )
        OR
        (
            v_phone IS NOT NULL
            AND c.phone = v_phone
        )
        OR
        (
            v_full_name IS NOT NULL
            AND private.normalise_customer_text(
                c.full_name
            ) = v_full_name
        )
        OR
        (
            v_organisation_name IS NOT NULL
            AND private.normalise_customer_text(
                c.organisation_name
            ) = v_organisation_name
        )
    );


    -- Require explicit verification when matches exist.

    IF v_match_count > 0
        AND v_reason IS NULL
    THEN
        RAISE EXCEPTION
            'Potential duplicate customers detected. Manual review is required.'
            USING ERRCODE = 'P0001';
    END IF;


    RETURN jsonb_build_object(
        'duplicate_match_count',
            v_match_count,

        'duplicate_review_required',
            v_match_count > 0,

        'duplicate_review_reason',
            CASE
                WHEN v_match_count > 0
                THEN v_reason
                ELSE NULL
            END
    );

END;
$$;


-- =====================================================
-- 3. PROTECTED CUSTOMER CREATION
-- =====================================================

CREATE FUNCTION public.create_customer(
    p_customer_type TEXT,
    p_full_name TEXT,
    p_source TEXT,
    p_organisation_name TEXT DEFAULT NULL,
    p_email TEXT DEFAULT NULL,
    p_phone TEXT DEFAULT NULL,
    p_state TEXT DEFAULT NULL,
    p_city TEXT DEFAULT NULL,
    p_duplicate_review_reason TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_customer_id UUID;
    v_review JSONB;
BEGIN

    IF NOT private.is_super_admin() THEN
        RAISE EXCEPTION
            'Customer creation is not authorised.'
            USING ERRCODE = '42501';
    END IF;


    -- Enforce duplicate review before insertion.

    v_review := private.require_duplicate_review(
        p_full_name,
        p_email,
        p_phone,
        p_organisation_name,
        NULL,
        p_duplicate_review_reason
    );


    -- Reuse the established customer creation logic.

    v_customer_id :=
        private.create_customer_internal(
            p_customer_type,
            p_full_name,
            p_source,
            p_organisation_name,
            p_email,
            p_phone,
            p_state,
            p_city
        );


    -- Record additional review information when
    -- a potential duplicate has been accepted.

    IF (v_review ->> 'duplicate_review_required')::BOOLEAN
    THEN

        PERFORM private.write_audit_log(
            'CUSTOMER_CREATED',
            'customer',
            v_customer_id,
            v_review || jsonb_build_object(
                'event',
                'duplicate_review_confirmation'
            )
        );

    END IF;


    RETURN v_customer_id;

END;
$$;


-- =====================================================
-- 4. PROTECTED CUSTOMER UPDATE
-- =====================================================

CREATE FUNCTION public.update_customer(
    p_customer_id UUID,
    p_expected_updated_at TIMESTAMPTZ,
    p_customer_type TEXT,
    p_full_name TEXT,
    p_organisation_name TEXT DEFAULT NULL,
    p_email TEXT DEFAULT NULL,
    p_phone TEXT DEFAULT NULL,
    p_state TEXT DEFAULT NULL,
    p_city TEXT DEFAULT NULL,
    p_duplicate_review_reason TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_existing public.customers%ROWTYPE;
    v_customer_id UUID;
    v_review JSONB;
    v_identity_changed BOOLEAN;
BEGIN

    IF NOT private.is_super_admin() THEN
        RAISE EXCEPTION
            'Customer update is not authorised.'
            USING ERRCODE = '42501';
    END IF;


    -- Acquire the shared lock before customer row locks.

    PERFORM pg_advisory_xact_lock(20261130, 20);


    SELECT *
    INTO v_existing
    FROM public.customers
    WHERE id = p_customer_id
    FOR UPDATE;


    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Customer record not found.'
            USING ERRCODE = 'P0002';
    END IF;


    IF v_existing.status = 'archived' THEN
        RAISE EXCEPTION
            'Archived customers cannot be edited.'
            USING ERRCODE = '22023';
    END IF;


    IF p_expected_updated_at IS NULL
        OR v_existing.updated_at
            IS DISTINCT FROM p_expected_updated_at
    THEN
        RAISE EXCEPTION
            'Customer record has changed. Reload before editing.'
            USING ERRCODE = '40001';
    END IF;


    -- Determine whether identifying information
    -- has actually changed.

    v_identity_changed := (

        v_existing.customer_type
            IS DISTINCT FROM lower(btrim(p_customer_type))

        OR private.normalise_customer_text(
            v_existing.full_name
        )
            IS DISTINCT FROM
                private.normalise_customer_text(p_full_name)

        OR private.normalise_customer_text(
            v_existing.organisation_name
        )
            IS DISTINCT FROM
                private.normalise_customer_text(
                    p_organisation_name
                )

        OR v_existing.email
            IS DISTINCT FROM
                NULLIF(lower(btrim(p_email)), '')

        OR v_existing.phone
            IS DISTINCT FROM
                private.normalise_customer_phone(p_phone)

    );


    -- Only identity changes require another
    -- duplicate review.

    IF v_identity_changed THEN

        v_review := private.require_duplicate_review(
            p_full_name,
            p_email,
            p_phone,
            p_organisation_name,
            p_customer_id,
            p_duplicate_review_reason
        );

    END IF;


    -- Reuse the established customer update logic.

    v_customer_id :=
        private.update_customer_internal(
            p_customer_id,
            p_expected_updated_at,
            p_customer_type,
            p_full_name,
            p_organisation_name,
            p_email,
            p_phone,
            p_state,
            p_city
        );


    -- Record duplicate review confirmation.

    IF v_identity_changed
        AND COALESCE(
            (v_review ->> 'duplicate_review_required')::BOOLEAN,
            false
        )
    THEN

        PERFORM private.write_audit_log(
            'CUSTOMER_UPDATED',
            'customer',
            v_customer_id,
            v_review || jsonb_build_object(
                'event',
                'duplicate_review_confirmation'
            )
        );

    END IF;


    RETURN v_customer_id;

END;
$$;


-- =====================================================
-- 5. FUNCTION EXECUTION PRIVILEGES
-- =====================================================

REVOKE ALL ON FUNCTION private.require_duplicate_review(
    TEXT, TEXT, TEXT, TEXT, UUID, TEXT
)
FROM PUBLIC, anon, authenticated, service_role;


REVOKE ALL ON FUNCTION public.create_customer(
    TEXT, TEXT, TEXT, TEXT, TEXT,
    TEXT, TEXT, TEXT, TEXT
)
FROM PUBLIC, anon, authenticated, service_role;


REVOKE ALL ON FUNCTION public.update_customer(
    UUID, TIMESTAMPTZ,
    TEXT, TEXT, TEXT, TEXT,
    TEXT, TEXT, TEXT, TEXT
)
FROM PUBLIC, anon, authenticated, service_role;


GRANT EXECUTE ON FUNCTION public.create_customer(
    TEXT, TEXT, TEXT, TEXT, TEXT,
    TEXT, TEXT, TEXT, TEXT
)
TO authenticated;


GRANT EXECUTE ON FUNCTION public.update_customer(
    UUID, TIMESTAMPTZ,
    TEXT, TEXT, TEXT, TEXT,
    TEXT, TEXT, TEXT, TEXT
)
TO authenticated;


-- =====================================================
-- 6. DOCUMENTATION
-- =====================================================

COMMENT ON FUNCTION private.require_duplicate_review(
    TEXT, TEXT, TEXT, TEXT, UUID, TEXT
)
IS 'Enforces mandatory duplicate review across all customer records before identity mutations.';


COMMENT ON FUNCTION public.create_customer(
    TEXT, TEXT, TEXT, TEXT, TEXT,
    TEXT, TEXT, TEXT, TEXT
)
IS 'Controlled customer creation with mandatory duplicate review and transactional audit logging.';


COMMENT ON FUNCTION public.update_customer(
    UUID, TIMESTAMPTZ,
    TEXT, TEXT, TEXT, TEXT,
    TEXT, TEXT, TEXT, TEXT
)
IS 'Controlled customer update with mandatory duplicate review for identity changes.';


COMMIT;