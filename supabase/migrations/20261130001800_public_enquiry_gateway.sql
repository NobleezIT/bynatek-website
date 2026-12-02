BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- Step 20.4.9(H1): Public Enquiry Submission Gateway
-- =====================================================


-- =====================================================
-- 1. CREATE RESTRICTED DATABASE ROLE
-- =====================================================

CREATE ROLE bynatek_enquiry_gateway
    NOLOGIN
    NOSUPERUSER
    NOCREATEDB
    NOCREATEROLE
    NOINHERIT
    NOREPLICATION
    NOBYPASSRLS;


-- =====================================================
-- 2. RESTRICT DATABASE ACCESS
-- =====================================================

REVOKE ALL ON SCHEMA public
FROM bynatek_enquiry_gateway;

REVOKE ALL ON SCHEMA private
FROM bynatek_enquiry_gateway;

REVOKE ALL ON ALL TABLES IN SCHEMA public
FROM bynatek_enquiry_gateway;

REVOKE ALL ON ALL SEQUENCES IN SCHEMA public
FROM bynatek_enquiry_gateway;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA public
FROM bynatek_enquiry_gateway;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA private
FROM bynatek_enquiry_gateway;

GRANT USAGE ON SCHEMA public
TO bynatek_enquiry_gateway;


-- =====================================================
-- 3. PUBLIC ENQUIRY AUDIT HELPER
-- =====================================================

CREATE FUNCTION private.write_public_enquiry_audit(
    p_enquiry_id UUID,
    p_enquiry_reference TEXT,
    p_category TEXT,
    p_department TEXT
)
RETURNS VOID
LANGUAGE plpgsql
VOLATILE
SET search_path = ''
AS $$
BEGIN

    INSERT INTO public.audit_logs (
        actor_id,
        action,
        entity_type,
        entity_id,
        details
    )
    VALUES (
        NULL,
        'ENQUIRY_CREATED',
        'contact_enquiry',
        p_enquiry_id,
        jsonb_build_object(
            'enquiry_reference', p_enquiry_reference,
            'category', p_category,
            'department', p_department,
            'source', 'website',
            'status', 'new',
            'actor_type', 'public_visitor'
        )
    );

END;
$$;


-- =====================================================
-- 4. CONTROLLED PUBLIC ENQUIRY SUBMISSION
-- =====================================================

CREATE FUNCTION public.submit_contact_enquiry(
    p_submission_id UUID,
    p_full_name TEXT,
    p_category TEXT,
    p_subject TEXT,
    p_message TEXT,
    p_privacy_notice_version TEXT,
    p_privacy_acknowledged BOOLEAN,
    p_email TEXT DEFAULT NULL,
    p_phone TEXT DEFAULT NULL
)
RETURNS BOOLEAN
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
    v_email TEXT;
    v_phone TEXT;
BEGIN

    -- Only the dedicated gateway connection
    -- may execute this submission operation.

    IF session_user <> 'bynatek_enquiry_gateway' THEN
        RAISE EXCEPTION
            'Enquiry gateway access is not authorised.'
            USING ERRCODE = '42501';
    END IF;


    -- Validate the submission identifier.

    IF p_submission_id IS NULL THEN
        RAISE EXCEPTION
            'A submission identifier is required.'
            USING ERRCODE = '22023';
    END IF;


    -- Enforce privacy notice acknowledgement.

    IF p_privacy_acknowledged IS DISTINCT FROM true THEN
        RAISE EXCEPTION
            'Privacy notice acknowledgement is required.'
            USING ERRCODE = '22023';
    END IF;

    IF p_privacy_notice_version IS NULL
        OR char_length(
            btrim(p_privacy_notice_version)
        ) NOT BETWEEN 1 AND 100
    THEN
        RAISE EXCEPTION
            'Invalid privacy notice version.'
            USING ERRCODE = '22023';
    END IF;


    -- Validate submitted category.

    v_category := lower(btrim(p_category));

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


    -- Validate submitted text fields.

    IF p_full_name IS NULL
        OR char_length(
            btrim(p_full_name)
        ) NOT BETWEEN 1 AND 150
    THEN
        RAISE EXCEPTION
            'Invalid full name.'
            USING ERRCODE = '22023';
    END IF;

    IF p_subject IS NULL
        OR char_length(
            btrim(p_subject)
        ) NOT BETWEEN 1 AND 150
    THEN
        RAISE EXCEPTION
            'Invalid enquiry subject.'
            USING ERRCODE = '22023';
    END IF;

    IF p_message IS NULL
        OR char_length(
            btrim(p_message)
        ) NOT BETWEEN 1 AND 3000
    THEN
        RAISE EXCEPTION
            'Invalid enquiry message.'
            USING ERRCODE = '22023';
    END IF;


    -- Normalise contact information.

    v_email :=
        NULLIF(lower(btrim(p_email)), '');

    v_phone :=
        private.normalise_customer_phone(p_phone);

    IF v_email IS NULL
        AND v_phone IS NULL
    THEN
        RAISE EXCEPTION
            'An email address or phone number is required.'
            USING ERRCODE = '22023';
    END IF;

    IF v_email IS NOT NULL
        AND (
            char_length(v_email) > 254
            OR v_email !~
                '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'
        )
    THEN
        RAISE EXCEPTION
            'Invalid email address.'
            USING ERRCODE = '22023';
    END IF;


    -- Determine the responsible department
    -- using trusted database routing.

    v_department :=
        private.enquiry_category_department(
            v_category
        );


    -- Insert the enquiry using trusted system fields.
    -- Repeated submission IDs cannot overwrite
    -- previously submitted information.

    INSERT INTO public.contact_enquiries (
        submission_id,
        full_name,
        email,
        phone,
        category,
        subject,
        message,
        source,
        department,
        status,
        privacy_acknowledged_at,
        privacy_notice_version,
        created_by,
        updated_by
    )
    VALUES (
        p_submission_id,
        btrim(p_full_name),
        v_email,
        v_phone,
        v_category,
        btrim(p_subject),
        btrim(p_message),
        'website',
        v_department,
        'new',
        now(),
        btrim(p_privacy_notice_version),
        NULL,
        NULL
    )
    ON CONFLICT (submission_id)
    DO NOTHING

    RETURNING
        id,
        enquiry_reference
    INTO
        v_enquiry_id,
        v_enquiry_reference;


    -- Only newly inserted enquiries generate
    -- a corresponding audit record.

    IF v_enquiry_id IS NOT NULL THEN

        PERFORM private.write_public_enquiry_audit(
            v_enquiry_id,
            v_enquiry_reference,
            v_category,
            v_department
        );

    END IF;


    -- Return a uniform acknowledgement.
    -- Never expose existing enquiry information.

    RETURN true;

END;
$$;


-- =====================================================
-- 5. FUNCTION EXECUTION PRIVILEGES
-- =====================================================

REVOKE ALL ON FUNCTION
    private.write_public_enquiry_audit(
        UUID, TEXT, TEXT, TEXT
    )
FROM PUBLIC,
     anon,
     authenticated,
     service_role,
     bynatek_enquiry_gateway;


REVOKE ALL ON FUNCTION
    public.submit_contact_enquiry(
        UUID,
        TEXT,
        TEXT,
        TEXT,
        TEXT,
        TEXT,
        BOOLEAN,
        TEXT,
        TEXT
    )
FROM PUBLIC,
     anon,
     authenticated,
     service_role,
     bynatek_enquiry_gateway;


GRANT EXECUTE ON FUNCTION
    public.submit_contact_enquiry(
        UUID,
        TEXT,
        TEXT,
        TEXT,
        TEXT,
        TEXT,
        BOOLEAN,
        TEXT,
        TEXT
    )
TO bynatek_enquiry_gateway;


-- =====================================================
-- 6. DOCUMENTATION
-- =====================================================

COMMENT ON ROLE bynatek_enquiry_gateway
IS 'Restricted server-side database identity for public website enquiry submissions.';


COMMENT ON FUNCTION
    private.write_public_enquiry_audit(
        UUID, TEXT, TEXT, TEXT
    )
IS 'Records public enquiry creation without a staff actor or raw customer information.';


COMMENT ON FUNCTION
    public.submit_contact_enquiry(
        UUID,
        TEXT,
        TEXT,
        TEXT,
        TEXT,
        TEXT,
        BOOLEAN,
        TEXT,
        TEXT
    )
IS 'Restricted, idempotent website enquiry submission with transactional audit logging.';


COMMIT;