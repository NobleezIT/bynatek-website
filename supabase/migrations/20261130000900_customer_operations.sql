BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- Step 20.4.9(B): Controlled Customer Operations
-- =====================================================


-- =====================================================
-- 1. TELEPHONE NUMBER NORMALISATION
-- =====================================================

CREATE FUNCTION private.normalise_customer_phone(
    p_phone TEXT
)
RETURNS TEXT
LANGUAGE plpgsql
IMMUTABLE
SET search_path = ''
AS $$
DECLARE
    v_phone TEXT;
BEGIN

    IF p_phone IS NULL OR btrim(p_phone) = '' THEN
        RETURN NULL;
    END IF;

    v_phone := regexp_replace(
        btrim(p_phone),
        '[[:space:]().-]+',
        '',
        'g'
    );

    -- Nigerian local telephone number.

    IF v_phone ~ '^0[0-9]{10}$' THEN

        v_phone := '+234' || substring(v_phone FROM 2);

    -- Nigerian country code without plus sign.

    ELSIF v_phone ~ '^234[0-9]{10}$' THEN

        v_phone := '+' || v_phone;

    -- International dialling prefix.

    ELSIF v_phone ~ '^00[1-9][0-9]+$' THEN

        v_phone := '+' || substring(v_phone FROM 3);

    END IF;


    -- Validate international telephone format.

    IF v_phone !~ '^\+[1-9][0-9]{7,14}$' THEN
        RAISE EXCEPTION
            'Invalid telephone number.'
            USING ERRCODE = '22023';
    END IF;

    RETURN v_phone;

END;
$$;


-- =====================================================
-- 2. CONTROLLED CUSTOMER CREATION
-- =====================================================

CREATE FUNCTION public.create_customer(
    p_customer_type TEXT,
    p_full_name TEXT,
    p_source TEXT,
    p_organisation_name TEXT DEFAULT NULL,
    p_email TEXT DEFAULT NULL,
    p_phone TEXT DEFAULT NULL,
    p_state TEXT DEFAULT NULL,
    p_city TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_actor_id UUID;
    v_customer_id UUID;
    v_customer_reference TEXT;
BEGIN

    -- Verify administrative authority.

    IF NOT private.is_super_admin() THEN
        RAISE EXCEPTION
            'Customer creation is not authorised.'
            USING ERRCODE = '42501';
    END IF;

    v_actor_id := auth.uid();


    -- Create the customer using trusted system fields.

    INSERT INTO public.customers (
        customer_type,
        full_name,
        organisation_name,
        email,
        phone,
        state,
        city,
        status,
        source,
        created_by,
        updated_by
    )
    VALUES (
        lower(btrim(p_customer_type)),
        btrim(p_full_name),
        NULLIF(btrim(p_organisation_name), ''),
        NULLIF(lower(btrim(p_email)), ''),
        private.normalise_customer_phone(p_phone),
        NULLIF(btrim(p_state), ''),
        NULLIF(btrim(p_city), ''),
        'prospect',
        lower(btrim(p_source)),
        v_actor_id,
        v_actor_id
    )
    RETURNING
        id,
        customer_reference
    INTO
        v_customer_id,
        v_customer_reference;


    -- Record the operation within the same transaction.

    PERFORM private.write_audit_log(
        'CUSTOMER_CREATED',
        'customer',
        v_customer_id,
        jsonb_build_object(
            'customer_reference', v_customer_reference,
            'customer_type', lower(btrim(p_customer_type)),
            'source', lower(btrim(p_source)),
            'status', 'prospect'
        )
    );


    RETURN v_customer_id;

END;
$$;


-- =====================================================
-- 3. CONTROLLED CUSTOMER UPDATE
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
    p_city TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_actor_id UUID;

    v_existing public.customers%ROWTYPE;

    v_customer_type TEXT;
    v_full_name TEXT;
    v_organisation_name TEXT;
    v_email TEXT;
    v_phone TEXT;
    v_state TEXT;
    v_city TEXT;

    v_changed_fields TEXT[] := ARRAY[]::TEXT[];

BEGIN

    -- Verify administrative authority.

    IF NOT private.is_super_admin() THEN
        RAISE EXCEPTION
            'Customer update is not authorised.'
            USING ERRCODE = '42501';
    END IF;

    v_actor_id := auth.uid();


    -- Lock the existing record during modification.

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


    -- Archived customers must be restored before editing.

    IF v_existing.status = 'archived' THEN
        RAISE EXCEPTION
            'Archived customers cannot be edited.'
            USING ERRCODE = '22023';
    END IF;


    -- Prevent accidental overwriting of a newer update.

    IF p_expected_updated_at IS NULL
        OR v_existing.updated_at
            IS DISTINCT FROM p_expected_updated_at
    THEN
        RAISE EXCEPTION
            'Customer record has changed. Reload before editing.'
            USING ERRCODE = '40001';
    END IF;


    -- Normalise submitted information.

    v_customer_type := lower(btrim(p_customer_type));

    v_full_name := btrim(p_full_name);

    v_organisation_name :=
        NULLIF(btrim(p_organisation_name), '');

    v_email :=
        NULLIF(lower(btrim(p_email)), '');

    v_phone :=
        private.normalise_customer_phone(p_phone);

    v_state :=
        NULLIF(btrim(p_state), '');

    v_city :=
        NULLIF(btrim(p_city), '');


    -- Identify changed fields without storing their values
    -- in the audit log.

    IF v_existing.customer_type
        IS DISTINCT FROM v_customer_type
    THEN
        v_changed_fields := array_append(
            v_changed_fields, 'customer_type'
        );
    END IF;

    IF v_existing.full_name
        IS DISTINCT FROM v_full_name
    THEN
        v_changed_fields := array_append(
            v_changed_fields, 'full_name'
        );
    END IF;

    IF v_existing.organisation_name
        IS DISTINCT FROM v_organisation_name
    THEN
        v_changed_fields := array_append(
            v_changed_fields, 'organisation_name'
        );
    END IF;

    IF v_existing.email
        IS DISTINCT FROM v_email
    THEN
        v_changed_fields := array_append(
            v_changed_fields, 'email'
        );
    END IF;

    IF v_existing.phone
        IS DISTINCT FROM v_phone
    THEN
        v_changed_fields := array_append(
            v_changed_fields, 'phone'
        );
    END IF;

    IF v_existing.state
        IS DISTINCT FROM v_state
    THEN
        v_changed_fields := array_append(
            v_changed_fields, 'state'
        );
    END IF;

    IF v_existing.city
        IS DISTINCT FROM v_city
    THEN
        v_changed_fields := array_append(
            v_changed_fields, 'city'
        );
    END IF;


    -- Do not generate unnecessary updates or audit records.

    IF cardinality(v_changed_fields) = 0 THEN
        RETURN p_customer_id;
    END IF;


    -- Update only approved editable fields.

    UPDATE public.customers
    SET
        customer_type = v_customer_type,
        full_name = v_full_name,
        organisation_name = v_organisation_name,
        email = v_email,
        phone = v_phone,
        state = v_state,
        city = v_city,
        updated_by = v_actor_id
    WHERE id = p_customer_id;


    -- Record the update.

    PERFORM private.write_audit_log(
        'CUSTOMER_UPDATED',
        'customer',
        p_customer_id,
        jsonb_build_object(
            'customer_reference',
                v_existing.customer_reference,
            'changed_fields',
                to_jsonb(v_changed_fields)
        )
    );


    RETURN p_customer_id;

END;
$$;


-- =====================================================
-- 4. RESTRICT FUNCTION EXECUTION
-- =====================================================

REVOKE ALL ON FUNCTION
    private.normalise_customer_phone(TEXT)
FROM PUBLIC, anon, authenticated;


REVOKE ALL ON FUNCTION public.create_customer(
    TEXT, TEXT, TEXT, TEXT,
    TEXT, TEXT, TEXT, TEXT
)
FROM PUBLIC, anon, authenticated;


REVOKE ALL ON FUNCTION public.update_customer(
    UUID, TIMESTAMPTZ,
    TEXT, TEXT, TEXT, TEXT,
    TEXT, TEXT, TEXT
)
FROM PUBLIC, anon, authenticated;


-- Authenticated sessions may invoke these operations.
-- Internal role checks restrict actual execution
-- to active super administrators.

GRANT EXECUTE ON FUNCTION public.create_customer(
    TEXT, TEXT, TEXT, TEXT,
    TEXT, TEXT, TEXT, TEXT
)
TO authenticated;


GRANT EXECUTE ON FUNCTION public.update_customer(
    UUID, TIMESTAMPTZ,
    TEXT, TEXT, TEXT, TEXT,
    TEXT, TEXT, TEXT
)
TO authenticated;


-- =====================================================
-- 5. DOCUMENTATION
-- =====================================================

COMMENT ON FUNCTION
    private.normalise_customer_phone(TEXT)
IS 'Normalises Nigerian and international telephone numbers.';


COMMENT ON FUNCTION public.create_customer(
    TEXT, TEXT, TEXT, TEXT,
    TEXT, TEXT, TEXT, TEXT
)
IS 'Controlled super administrator customer creation with transactional audit logging.';


COMMENT ON FUNCTION public.update_customer(
    UUID, TIMESTAMPTZ,
    TEXT, TEXT, TEXT, TEXT,
    TEXT, TEXT, TEXT
)
IS 'Controlled super administrator customer update with concurrency checks and transactional audit logging.';


COMMIT;