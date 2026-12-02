BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- Step 20.4.9(D2.2): Transactional Customer Merging
-- =====================================================

CREATE FUNCTION public.merge_customers(
    p_primary_customer_id UUID,
    p_duplicate_customer_id UUID,
    p_primary_expected_updated_at TIMESTAMPTZ,
    p_duplicate_expected_updated_at TIMESTAMPTZ,
    p_transfer_departments TEXT[],
    p_reason TEXT
)
RETURNS UUID
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_actor_id UUID;

    v_primary public.customers%ROWTYPE;
    v_duplicate public.customers%ROWTYPE;

    v_department TEXT;
    v_reason TEXT;

    v_enquiries_transferred INTEGER := 0;
    v_registrations_transferred INTEGER := 0;
    v_merge_references_updated INTEGER := 0;
    v_departments_deactivated INTEGER := 0;

BEGIN

    -- =================================================
    -- 1. AUTHORISATION
    -- =================================================

    IF NOT private.is_super_admin() THEN
        RAISE EXCEPTION
            'Customer merging is not authorised.'
            USING ERRCODE = '42501';
    END IF;

    v_actor_id := auth.uid();


    -- =================================================
    -- 2. VALIDATE MERGE PARAMETERS
    -- =================================================

    IF p_primary_customer_id IS NULL
        OR p_duplicate_customer_id IS NULL
        OR p_primary_customer_id = p_duplicate_customer_id
    THEN
        RAISE EXCEPTION
            'Two distinct customer records are required.'
            USING ERRCODE = '22023';
    END IF;


    v_reason := lower(btrim(p_reason));

    IF v_reason IS NULL
        OR v_reason NOT IN (
            'verified_same_individual',
            'verified_same_organisation',
            'verified_duplicate_registration',
            'verified_administrative_duplicate'
        )
    THEN
        RAISE EXCEPTION
            'A valid duplicate verification reason is required.'
            USING ERRCODE = '22023';
    END IF;


    -- An empty array is valid and means that no
    -- additional departments should be transferred.
    -- NULL is rejected to require explicit selection.

    IF p_transfer_departments IS NULL THEN
        RAISE EXCEPTION
            'Departmental transfer selection is required.'
            USING ERRCODE = '22023';
    END IF;


    IF cardinality(p_transfer_departments) > 5
        OR EXISTS (
            SELECT 1
            FROM unnest(p_transfer_departments) AS d(department)
            WHERE d.department IS NULL
            OR d.department NOT IN (
                'academy',
                'professional_services',
                'it_solutions',
                'find_an_expert',
                'finance'
            )
        )
    THEN
        RAISE EXCEPTION
            'Invalid departmental transfer selection.'
            USING ERRCODE = '22023';
    END IF;


    IF cardinality(p_transfer_departments) <>
        (
            SELECT COUNT(DISTINCT d.department)
            FROM unnest(p_transfer_departments) AS d(department)
        )
    THEN
        RAISE EXCEPTION
            'Repeated departmental selections are not allowed.'
            USING ERRCODE = '22023';
    END IF;


    -- =================================================
    -- 3. SERIALISE MERGE OPERATIONS
    -- =================================================

    -- Prevent overlapping merge operations from
    -- creating inconsistent merge relationships.

    PERFORM pg_advisory_xact_lock(20261130, 20);


    -- Lock both customer records in a consistent order.

    PERFORM c.id
    FROM public.customers AS c
    WHERE c.id IN (
        p_primary_customer_id,
        p_duplicate_customer_id
    )
    ORDER BY c.id
    FOR UPDATE;


    SELECT *
    INTO v_primary
    FROM public.customers
    WHERE id = p_primary_customer_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Primary customer record not found.'
            USING ERRCODE = 'P0002';
    END IF;


    SELECT *
    INTO v_duplicate
    FROM public.customers
    WHERE id = p_duplicate_customer_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Duplicate customer record not found.'
            USING ERRCODE = 'P0002';
    END IF;


    -- =================================================
    -- 4. VERIFY CUSTOMER ELIGIBILITY
    -- =================================================

    IF v_primary.status = 'archived'
        OR v_primary.merged_into_customer_id IS NOT NULL
    THEN
        RAISE EXCEPTION
            'The primary customer must be an unmerged, non-archived record.'
            USING ERRCODE = '22023';
    END IF;


    IF v_duplicate.merged_into_customer_id IS NOT NULL THEN
        RAISE EXCEPTION
            'This duplicate has already been merged.'
            USING ERRCODE = '22023';
    END IF;


    IF v_primary.customer_type
        IS DISTINCT FROM v_duplicate.customer_type
    THEN
        RAISE EXCEPTION
            'Customer types must match before merging.'
            USING ERRCODE = '22023';
    END IF;


    -- Prevent merging records changed since review.

    IF p_primary_expected_updated_at IS NULL
        OR p_duplicate_expected_updated_at IS NULL
        OR v_primary.updated_at
            IS DISTINCT FROM p_primary_expected_updated_at
        OR v_duplicate.updated_at
            IS DISTINCT FROM p_duplicate_expected_updated_at
    THEN
        RAISE EXCEPTION
            'Customer information has changed. Reload both records.'
            USING ERRCODE = '40001';
    END IF;


    -- =================================================
    -- 5. VALIDATE DEPARTMENTAL TRANSFERS
    -- =================================================

    -- Only active relationships belonging to the
    -- duplicate customer may be selected for transfer.

    IF EXISTS (
        SELECT 1
        FROM unnest(p_transfer_departments) AS d(department)
        WHERE NOT EXISTS (
            SELECT 1
            FROM public.customer_departments AS cd
            WHERE cd.customer_id = p_duplicate_customer_id
            AND cd.department = d.department
            AND cd.is_active = true
        )
    )
    THEN
        RAISE EXCEPTION
            'Selected departments must belong to active duplicate relationships.'
            USING ERRCODE = '22023';
    END IF;


    -- =================================================
    -- 6. TRANSFER APPROVED DEPARTMENTAL RELATIONSHIPS
    -- =================================================

    FOREACH v_department IN ARRAY p_transfer_departments
    LOOP

        -- Reuse the existing controlled assignment
        -- function and its transactional audit logging.

        PERFORM public.assign_customer_department(
            p_primary_customer_id,
            v_department
        );

    END LOOP;


    -- =================================================
    -- 7. TRANSFER LINKED CONTACT ENQUIRIES
    -- =================================================

    UPDATE public.contact_enquiries
    SET
        customer_id = p_primary_customer_id,
        updated_by = v_actor_id
    WHERE customer_id = p_duplicate_customer_id;

    GET DIAGNOSTICS
        v_enquiries_transferred = ROW_COUNT;


    -- =================================================
    -- 8. TRANSFER LINKED REGISTRATION REQUESTS
    -- =================================================

    UPDATE public.customer_registration_requests
    SET customer_id = p_primary_customer_id
    WHERE customer_id = p_duplicate_customer_id
    AND status = 'approved';

    GET DIAGNOSTICS
        v_registrations_transferred = ROW_COUNT;


    -- =================================================
    -- 9. RECONCILE PREVIOUS MERGE REFERENCES
    -- =================================================

    -- If older duplicates point to the customer being
    -- merged, redirect them to the retained customer.

    UPDATE public.customers
    SET
        merged_into_customer_id = p_primary_customer_id,
        updated_by = v_actor_id
    WHERE merged_into_customer_id = p_duplicate_customer_id;

    GET DIAGNOSTICS
        v_merge_references_updated = ROW_COUNT;


    -- =================================================
    -- 10. DEACTIVATE DUPLICATE RELATIONSHIPS
    -- =================================================

    FOR v_department IN

        SELECT cd.department
        FROM public.customer_departments AS cd
        WHERE cd.customer_id = p_duplicate_customer_id
        AND cd.is_active = true
        ORDER BY cd.department

    LOOP

        PERFORM public.deactivate_customer_department(
            p_duplicate_customer_id,
            v_department
        );

        v_departments_deactivated :=
            v_departments_deactivated + 1;

    END LOOP;


    -- =================================================
    -- 11. ARCHIVE THE DUPLICATE
    -- =================================================

    UPDATE public.customers
    SET
        status = 'archived',
        archived_at = COALESCE(archived_at, now()),
        archived_by = COALESCE(archived_by, v_actor_id),
        merged_into_customer_id = p_primary_customer_id,
        updated_by = v_actor_id
    WHERE id = p_duplicate_customer_id;


    -- Refresh the retained customer's modification
    -- timestamp through the existing update trigger.

    UPDATE public.customers
    SET updated_by = v_actor_id
    WHERE id = p_primary_customer_id;


    -- =================================================
    -- 12. RECORD THE MERGE
    -- =================================================

    PERFORM private.write_audit_log(
        'CUSTOMER_MERGED',
        'customer',
        p_primary_customer_id,
        jsonb_build_object(

            'primary_customer_id',
                p_primary_customer_id,

            'primary_customer_reference',
                v_primary.customer_reference,

            'duplicate_customer_id',
                p_duplicate_customer_id,

            'duplicate_customer_reference',
                v_duplicate.customer_reference,

            'reason',
                v_reason,

            'approved_departments',
                to_jsonb(p_transfer_departments),

            'duplicate_departments_deactivated',
                v_departments_deactivated,

            'enquiries_transferred',
                v_enquiries_transferred,

            'registrations_transferred',
                v_registrations_transferred,

            'previous_merge_references_updated',
                v_merge_references_updated,

            'duplicate_status',
                'archived'

        )
    );


    RETURN p_primary_customer_id;

END;
$$;


-- =====================================================
-- 13. RESTRICT FUNCTION EXECUTION
-- =====================================================

REVOKE ALL ON FUNCTION public.merge_customers(
    UUID,
    UUID,
    TIMESTAMPTZ,
    TIMESTAMPTZ,
    TEXT[],
    TEXT
)
FROM PUBLIC, anon, authenticated;


GRANT EXECUTE ON FUNCTION public.merge_customers(
    UUID,
    UUID,
    TIMESTAMPTZ,
    TIMESTAMPTZ,
    TEXT[],
    TEXT
)
TO authenticated;


COMMENT ON FUNCTION public.merge_customers(
    UUID,
    UUID,
    TIMESTAMPTZ,
    TIMESTAMPTZ,
    TEXT[],
    TEXT
)
IS 'Transactionally merges manually verified duplicate customers with explicit departmental selection, relationship reconciliation and audit logging.';


COMMIT;