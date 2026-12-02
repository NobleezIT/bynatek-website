BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- Step 20.4.9(C): Customer Department Operations
-- =====================================================


-- =====================================================
-- 1. ASSIGN OR REACTIVATE CUSTOMER DEPARTMENT
-- =====================================================

CREATE FUNCTION public.assign_customer_department(
    p_customer_id UUID,
    p_department TEXT
)
RETURNS UUID
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_actor_id UUID;
    v_department TEXT;
    v_customer public.customers%ROWTYPE;
    v_relationship public.customer_departments%ROWTYPE;
    v_action TEXT;
BEGIN

    -- Verify administrative authority.

    IF NOT private.is_super_admin() THEN
        RAISE EXCEPTION
            'Department assignment is not authorised.'
            USING ERRCODE = '42501';
    END IF;

    v_actor_id := auth.uid();

    v_department := lower(btrim(p_department));


    -- Validate the department.

    IF v_department IS NULL
        OR v_department NOT IN (
            'academy',
            'professional_services',
            'it_solutions',
            'find_an_expert',
            'finance'
        )
    THEN
        RAISE EXCEPTION
            'Invalid customer department.'
            USING ERRCODE = '22023';
    END IF;


    -- Lock the customer before changing relationships.
    -- This also serialises relationship operations
    -- affecting the same customer.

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


    -- Archived customers cannot receive new access.

    IF v_customer.status = 'archived' THEN
        RAISE EXCEPTION
            'Archived customers cannot be assigned to departments.'
            USING ERRCODE = '22023';
    END IF;


    -- Inspect the existing departmental relationship.

    SELECT *
    INTO v_relationship
    FROM public.customer_departments
    WHERE customer_id = p_customer_id
    AND department = v_department
    FOR UPDATE;


    IF FOUND THEN

        -- An existing active relationship requires
        -- no additional modification.

        IF v_relationship.is_active THEN
            RETURN p_customer_id;
        END IF;


        -- Reactivate the existing relationship.

        UPDATE public.customer_departments
        SET
            is_active = true,
            assigned_by = v_actor_id,
            assigned_at = now(),
            deactivated_by = NULL,
            deactivated_at = NULL
        WHERE customer_id = p_customer_id
        AND department = v_department;


        v_action := 'CUSTOMER_DEPARTMENT_REACTIVATED';

    ELSE

        -- Create a new departmental relationship.

        INSERT INTO public.customer_departments (
            customer_id,
            department,
            is_active,
            assigned_by,
            assigned_at
        )
        VALUES (
            p_customer_id,
            v_department,
            true,
            v_actor_id,
            now()
        );


        v_action := 'CUSTOMER_DEPARTMENT_ASSIGNED';

    END IF;


    -- Record the relationship change.

    PERFORM private.write_audit_log(
        v_action,
        'customer_department',
        p_customer_id,
        jsonb_build_object(
            'customer_reference',
                v_customer.customer_reference,
            'department',
                v_department,
            'is_active',
                true
        )
    );


    RETURN p_customer_id;

END;
$$;


-- =====================================================
-- 2. DEACTIVATE CUSTOMER DEPARTMENT
-- =====================================================

CREATE FUNCTION public.deactivate_customer_department(
    p_customer_id UUID,
    p_department TEXT
)
RETURNS UUID
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_actor_id UUID;
    v_department TEXT;
    v_customer public.customers%ROWTYPE;
    v_relationship public.customer_departments%ROWTYPE;
BEGIN

    -- Verify administrative authority.

    IF NOT private.is_super_admin() THEN
        RAISE EXCEPTION
            'Department deactivation is not authorised.'
            USING ERRCODE = '42501';
    END IF;

    v_actor_id := auth.uid();

    v_department := lower(btrim(p_department));


    -- Validate the department.

    IF v_department IS NULL
        OR v_department NOT IN (
            'academy',
            'professional_services',
            'it_solutions',
            'find_an_expert',
            'finance'
        )
    THEN
        RAISE EXCEPTION
            'Invalid customer department.'
            USING ERRCODE = '22023';
    END IF;


    -- Lock the customer record.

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


    -- Lock the departmental relationship.

    SELECT *
    INTO v_relationship
    FROM public.customer_departments
    WHERE customer_id = p_customer_id
    AND department = v_department
    FOR UPDATE;


    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Customer department relationship not found.'
            USING ERRCODE = 'P0002';
    END IF;


    -- Avoid unnecessary repeated deactivation.

    IF NOT v_relationship.is_active THEN
        RETURN p_customer_id;
    END IF;


    -- Revoke departmental access without deleting
    -- the relationship record.

    UPDATE public.customer_departments
    SET
        is_active = false,
        deactivated_by = v_actor_id,
        deactivated_at = now()
    WHERE customer_id = p_customer_id
    AND department = v_department;


    -- Record the deactivation.

    PERFORM private.write_audit_log(
        'CUSTOMER_DEPARTMENT_DEACTIVATED',
        'customer_department',
        p_customer_id,
        jsonb_build_object(
            'customer_reference',
                v_customer.customer_reference,
            'department',
                v_department,
            'is_active',
                false
        )
    );


    RETURN p_customer_id;

END;
$$;


-- =====================================================
-- 3. RESTRICT FUNCTION EXECUTION
-- =====================================================

REVOKE ALL ON FUNCTION
    public.assign_customer_department(UUID, TEXT)
FROM PUBLIC, anon, authenticated;


REVOKE ALL ON FUNCTION
    public.deactivate_customer_department(UUID, TEXT)
FROM PUBLIC, anon, authenticated;


GRANT EXECUTE ON FUNCTION
    public.assign_customer_department(UUID, TEXT)
TO authenticated;


GRANT EXECUTE ON FUNCTION
    public.deactivate_customer_department(UUID, TEXT)
TO authenticated;


-- =====================================================
-- 4. DOCUMENTATION
-- =====================================================

COMMENT ON FUNCTION
    public.assign_customer_department(UUID, TEXT)
IS 'Allows active super administrators to assign or reactivate customer departmental relationships with transactional audit logging.';


COMMENT ON FUNCTION
    public.deactivate_customer_department(UUID, TEXT)
IS 'Allows active super administrators to deactivate customer departmental relationships without deleting their records.';

COMMIT;