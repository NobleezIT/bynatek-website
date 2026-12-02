BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- Step 20.4.9(A): Customer Management Audit Foundation
-- =====================================================


-- =====================================================
-- 1. PRIVATE AUDIT LOGGING FUNCTION
-- =====================================================

CREATE FUNCTION private.write_audit_log(
    p_action TEXT,
    p_entity_type TEXT,
    p_entity_id UUID,
    p_details JSONB DEFAULT '{}'::JSONB
)
RETURNS UUID
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_actor_id UUID;
    v_audit_id UUID;
BEGIN

    -- Derive the actor from the authenticated session.
    -- Never accept an actor ID supplied by the caller.

    v_actor_id := auth.uid();


    -- Only active staff may use this audit pathway.

    IF v_actor_id IS NULL
        OR NOT private.is_active_staff()
    THEN
        RAISE EXCEPTION
            'Unauthorised audit operation.'
            USING ERRCODE = '42501';
    END IF;


    -- Require an approved customer management action.

    IF p_action IS NULL
        OR p_action NOT IN (
            'CUSTOMER_CREATED',
            'CUSTOMER_UPDATED',
            'CUSTOMER_ARCHIVED',
            'CUSTOMER_RESTORED',
            'CUSTOMER_MERGED',

            'CUSTOMER_DEPARTMENT_ASSIGNED',
            'CUSTOMER_DEPARTMENT_DEACTIVATED',
            'CUSTOMER_DEPARTMENT_REACTIVATED',

            'REGISTRATION_REQUEST_CREATED',
            'REGISTRATION_REQUEST_REVIEW_STARTED',
            'REGISTRATION_REQUEST_APPROVED',
            'REGISTRATION_REQUEST_REJECTED',
            'REGISTRATION_REQUEST_CANCELLED',

            'ENQUIRY_CREATED',
            'ENQUIRY_ASSIGNED',
            'ENQUIRY_TRANSFERRED',
            'ENQUIRY_STATUS_CHANGED',
            'ENQUIRY_CUSTOMER_LINKED',
            'ENQUIRY_RESOLVED',
            'ENQUIRY_CLOSED',
            'ENQUIRY_REOPENED'
        )
    THEN
        RAISE EXCEPTION
            'Invalid audit action.'
            USING ERRCODE = '22023';
    END IF;


    -- Restrict entity types.

    IF p_entity_type IS NULL
        OR p_entity_type NOT IN (
            'customer',
            'customer_department',
            'customer_registration_request',
            'contact_enquiry'
        )
    THEN
        RAISE EXCEPTION
            'Invalid audit entity type.'
            USING ERRCODE = '22023';
    END IF;


    -- Validate action and entity consistency.

    IF NOT (
        (
            p_entity_type = 'customer'
            AND p_action IN (
                'CUSTOMER_CREATED',
                'CUSTOMER_UPDATED',
                'CUSTOMER_ARCHIVED',
                'CUSTOMER_RESTORED',
                'CUSTOMER_MERGED'
            )
        )
        OR
        (
            p_entity_type = 'customer_department'
            AND p_action IN (
                'CUSTOMER_DEPARTMENT_ASSIGNED',
                'CUSTOMER_DEPARTMENT_DEACTIVATED',
                'CUSTOMER_DEPARTMENT_REACTIVATED'
            )
        )
        OR
        (
            p_entity_type = 'customer_registration_request'
            AND p_action IN (
                'REGISTRATION_REQUEST_CREATED',
                'REGISTRATION_REQUEST_REVIEW_STARTED',
                'REGISTRATION_REQUEST_APPROVED',
                'REGISTRATION_REQUEST_REJECTED',
                'REGISTRATION_REQUEST_CANCELLED'
            )
        )
        OR
        (
            p_entity_type = 'contact_enquiry'
            AND p_action IN (
                'ENQUIRY_CREATED',
                'ENQUIRY_ASSIGNED',
                'ENQUIRY_TRANSFERRED',
                'ENQUIRY_STATUS_CHANGED',
                'ENQUIRY_CUSTOMER_LINKED',
                'ENQUIRY_RESOLVED',
                'ENQUIRY_CLOSED',
                'ENQUIRY_REOPENED'
            )
        )
    )
    THEN
        RAISE EXCEPTION
            'Audit action does not match entity type.'
            USING ERRCODE = '22023';
    END IF;


    -- Require an entity identifier.

    IF p_entity_id IS NULL THEN
        RAISE EXCEPTION
            'Audit entity identifier is required.'
            USING ERRCODE = '22023';
    END IF;


    -- Require structured audit metadata.

    IF p_details IS NULL
        OR jsonb_typeof(p_details) <> 'object'
    THEN
        RAISE EXCEPTION
            'Audit details must be a JSON object.'
            USING ERRCODE = '22023';
    END IF;


    -- Limit audit metadata size.

    IF octet_length(p_details::TEXT) > 8192 THEN
        RAISE EXCEPTION
            'Audit details exceed the permitted size.'
            USING ERRCODE = '22023';
    END IF;


    -- Insert the audit record.

    INSERT INTO public.audit_logs (
        actor_id,
        action,
        entity_type,
        entity_id,
        details
    )
    VALUES (
        v_actor_id,
        p_action,
        p_entity_type,
        p_entity_id,
        p_details
    )
    RETURNING id INTO v_audit_id;


    RETURN v_audit_id;

END;
$$;


-- =====================================================
-- 2. RESTRICT DIRECT FUNCTION EXECUTION
-- =====================================================

REVOKE ALL ON FUNCTION private.write_audit_log(
    TEXT,
    TEXT,
    UUID,
    JSONB
)
FROM PUBLIC, anon, authenticated;


-- =====================================================
-- 3. PRESERVE AUDIT TABLE SECURITY
-- =====================================================

ALTER TABLE public.audit_logs
    ENABLE ROW LEVEL SECURITY;

REVOKE INSERT, UPDATE, DELETE, TRUNCATE
ON TABLE public.audit_logs
FROM PUBLIC, anon, authenticated;


-- =====================================================
-- 4. DOCUMENTATION
-- =====================================================

COMMENT ON FUNCTION private.write_audit_log(
    TEXT,
    TEXT,
    UUID,
    JSONB
)
IS 'Internal audit writer for authorised customer management operations. Actor identity is derived from the authenticated session. Direct application execution is prohibited.';

COMMIT;