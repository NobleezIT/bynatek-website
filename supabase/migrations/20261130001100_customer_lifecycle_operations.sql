BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- Step 20.4.9(D1): Customer Lifecycle Operations
-- =====================================================


-- =====================================================
-- 1. CHANGE CUSTOMER STATUS
-- =====================================================

CREATE FUNCTION public.change_customer_status(
    p_customer_id UUID,
    p_status TEXT,
    p_expected_updated_at TIMESTAMPTZ
)
RETURNS UUID
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_customer public.customers%ROWTYPE;
    v_status TEXT;
BEGIN

    IF NOT private.is_super_admin() THEN
        RAISE EXCEPTION
            'Customer status change is not authorised.'
            USING ERRCODE = '42501';
    END IF;


    v_status := lower(btrim(p_status));


    IF v_status IS NULL
        OR v_status NOT IN (
            'prospect',
            'active',
            'inactive'
        )
    THEN
        RAISE EXCEPTION
            'Invalid customer status.'
            USING ERRCODE = '22023';
    END IF;


    SELECT *
    INTO v_customer
    FROM public.customers
    WHERE id = p_customer_id
    FOR UPDATE;


    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Customer record not found.'
            USING ERRCODE = 'P0002';
    END IF;


    IF v_customer.status = 'archived' THEN
        RAISE EXCEPTION
            'Archived customers must be restored first.'
            USING ERRCODE = '22023';
    END IF;


    IF p_expected_updated_at IS NULL
        OR v_customer.updated_at
            IS DISTINCT FROM p_expected_updated_at
    THEN
        RAISE EXCEPTION
            'Customer record has changed. Reload before continuing.'
            USING ERRCODE = '40001';
    END IF;


    -- Repeated requests do not generate additional logs.

    IF v_customer.status = v_status THEN
        RETURN p_customer_id;
    END IF;


    -- Validate ordinary lifecycle transitions.

    IF NOT (
        (
            v_customer.status = 'prospect'
            AND v_status IN ('active', 'inactive')
        )
        OR
        (
            v_customer.status = 'active'
            AND v_status = 'inactive'
        )
        OR
        (
            v_customer.status = 'inactive'
            AND v_status = 'active'
        )
    )
    THEN
        RAISE EXCEPTION
            'Invalid customer status transition.'
            USING ERRCODE = '22023';
    END IF;


    UPDATE public.customers
    SET
        status = v_status,
        updated_by = auth.uid()
    WHERE id = p_customer_id;


    PERFORM private.write_audit_log(
        'CUSTOMER_UPDATED',
        'customer',
        p_customer_id,
        jsonb_build_object(
            'customer_reference',
                v_customer.customer_reference,
            'changed_fields',
                jsonb_build_array('status'),
            'previous_status',
                v_customer.status,
            'new_status',
                v_status
        )
    );


    RETURN p_customer_id;

END;
$$;


-- =====================================================
-- 2. ARCHIVE CUSTOMER
-- =====================================================

CREATE FUNCTION public.archive_customer(
    p_customer_id UUID,
    p_expected_updated_at TIMESTAMPTZ,
    p_reason TEXT
)
RETURNS UUID
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_customer public.customers%ROWTYPE;
    v_reason TEXT;
BEGIN

    IF NOT private.is_super_admin() THEN
        RAISE EXCEPTION
            'Customer archival is not authorised.'
            USING ERRCODE = '42501';
    END IF;


    v_reason := lower(btrim(p_reason));


    IF v_reason IS NULL
        OR v_reason NOT IN (
            'no_longer_required',
            'customer_requested',
            'administrative_correction',
            'retention_review',
            'other'
        )
    THEN
        RAISE EXCEPTION
            'Invalid archival reason.'
            USING ERRCODE = '22023';
    END IF;


    SELECT *
    INTO v_customer
    FROM public.customers
    WHERE id = p_customer_id
    FOR UPDATE;


    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Customer record not found.'
            USING ERRCODE = 'P0002';
    END IF;


    IF p_expected_updated_at IS NULL
        OR v_customer.updated_at
            IS DISTINCT FROM p_expected_updated_at
    THEN
        RAISE EXCEPTION
            'Customer record has changed. Reload before continuing.'
            USING ERRCODE = '40001';
    END IF;


    IF v_customer.status = 'archived' THEN
        RETURN p_customer_id;
    END IF;


    UPDATE public.customers
    SET
        status = 'archived',
        archived_at = now(),
        archived_by = auth.uid(),
        updated_by = auth.uid()
    WHERE id = p_customer_id;


    PERFORM private.write_audit_log(
        'CUSTOMER_ARCHIVED',
        'customer',
        p_customer_id,
        jsonb_build_object(
            'customer_reference',
                v_customer.customer_reference,
            'previous_status',
                v_customer.status,
            'new_status',
                'archived',
            'reason',
                v_reason
        )
    );


    RETURN p_customer_id;

END;
$$;


-- =====================================================
-- 3. RESTORE ARCHIVED CUSTOMER
-- =====================================================

CREATE FUNCTION public.restore_customer(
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
    v_customer public.customers%ROWTYPE;
BEGIN

    IF NOT private.is_super_admin() THEN
        RAISE EXCEPTION
            'Customer restoration is not authorised.'
            USING ERRCODE = '42501';
    END IF;


    SELECT *
    INTO v_customer
    FROM public.customers
    WHERE id = p_customer_id
    FOR UPDATE;


    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Customer record not found.'
            USING ERRCODE = 'P0002';
    END IF;


    IF p_expected_updated_at IS NULL
        OR v_customer.updated_at
            IS DISTINCT FROM p_expected_updated_at
    THEN
        RAISE EXCEPTION
            'Customer record has changed. Reload before continuing.'
            USING ERRCODE = '40001';
    END IF;


    -- Merged duplicates cannot be restored.

    IF v_customer.merged_into_customer_id IS NOT NULL THEN
        RAISE EXCEPTION
            'Merged customer records cannot be restored.'
            USING ERRCODE = '22023';
    END IF;


    IF v_customer.status <> 'archived' THEN
        RAISE EXCEPTION
            'Only archived customers can be restored.'
            USING ERRCODE = '22023';
    END IF;


    -- Require a deliberate reactivation decision.

    UPDATE public.customers
    SET
        status = 'inactive',
        archived_at = NULL,
        archived_by = NULL,
        updated_by = auth.uid()
    WHERE id = p_customer_id;


    PERFORM private.write_audit_log(
        'CUSTOMER_RESTORED',
        'customer',
        p_customer_id,
        jsonb_build_object(
            'customer_reference',
                v_customer.customer_reference,
            'previous_status',
                'archived',
            'new_status',
                'inactive'
        )
    );


    RETURN p_customer_id;

END;
$$;


-- =====================================================
-- 4. RESTRICT FUNCTION EXECUTION
-- =====================================================

REVOKE ALL ON FUNCTION
    public.change_customer_status(
        UUID, TEXT, TIMESTAMPTZ
    )
FROM PUBLIC, anon, authenticated;


REVOKE ALL ON FUNCTION
    public.archive_customer(
        UUID, TIMESTAMPTZ, TEXT
    )
FROM PUBLIC, anon, authenticated;


REVOKE ALL ON FUNCTION
    public.restore_customer(
        UUID, TIMESTAMPTZ
    )
FROM PUBLIC, anon, authenticated;


GRANT EXECUTE ON FUNCTION
    public.change_customer_status(
        UUID, TEXT, TIMESTAMPTZ
    )
TO authenticated;


GRANT EXECUTE ON FUNCTION
    public.archive_customer(
        UUID, TIMESTAMPTZ, TEXT
    )
TO authenticated;


GRANT EXECUTE ON FUNCTION
    public.restore_customer(
        UUID, TIMESTAMPTZ
    )
TO authenticated;


-- =====================================================
-- 5. DOCUMENTATION
-- =====================================================

COMMENT ON FUNCTION
    public.change_customer_status(
        UUID, TEXT, TIMESTAMPTZ
    )
IS 'Controls ordinary customer lifecycle transitions with transactional audit logging.';


COMMENT ON FUNCTION
    public.archive_customer(
        UUID, TIMESTAMPTZ, TEXT
    )
IS 'Archives customers without deleting their records or relationships.';


COMMENT ON FUNCTION
    public.restore_customer(
        UUID, TIMESTAMPTZ
    )
IS 'Restores ordinary archived customers to inactive status. Merged duplicates cannot be restored.';

COMMIT;