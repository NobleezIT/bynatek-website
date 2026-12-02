BEGIN;
-- Step 20.4.10(G1): duplicate review snapshot enforcement.


CREATE OR REPLACE FUNCTION private.normalise_customer_text(p_value TEXT)
RETURNS TEXT LANGUAGE sql IMMUTABLE SET search_path = '' AS $$
 SELECT NULLIF(lower(btrim(regexp_replace(p_value, '[[:space:]]+', ' ', 'g'))), '');
$$;

CREATE OR REPLACE FUNCTION public.find_customer_duplicates(
    p_full_name TEXT DEFAULT NULL,
    p_email TEXT DEFAULT NULL,
    p_phone TEXT DEFAULT NULL,
    p_organisation_name TEXT DEFAULT NULL,
    p_state TEXT DEFAULT NULL,
    p_city TEXT DEFAULT NULL,
    p_exclude_customer_id UUID DEFAULT NULL
)
RETURNS TABLE (
    customer_id UUID,
    customer_reference TEXT,
    customer_type TEXT,
    full_name TEXT,
    organisation_name TEXT,
    email TEXT,
    phone TEXT,
    state TEXT,
    city TEXT,
    customer_status TEXT,
    match_strength TEXT,
    match_priority INTEGER,
    matched_fields TEXT[]
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_full_name TEXT;
    v_email TEXT;
    v_phone TEXT;
    v_organisation_name TEXT;
    v_state TEXT;
    v_city TEXT;
BEGIN

    -- Verify that the caller has an authorised role.

    IF NOT (
        private.is_super_admin()
        OR private.has_role('academy_manager')
        OR private.has_role('services_manager')
        OR private.has_role('expert_coordinator')
    )
    THEN
        RAISE EXCEPTION
            'Customer duplicate search is not authorised.'
            USING ERRCODE = '42501';
    END IF;


    -- Normalise submitted search information.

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

    v_state :=
        private.normalise_customer_text(p_state);

    v_city :=
        private.normalise_customer_text(p_city);


    -- Require at least one identifying field.

    IF v_full_name IS NULL
        AND v_email IS NULL
        AND v_phone IS NULL
        AND v_organisation_name IS NULL
    THEN
        RAISE EXCEPTION
            'At least one identifying field is required.'
            USING ERRCODE = '22023';
    END IF;


    -- Identify authorised potential matches.

    RETURN QUERY

    WITH candidates AS (

        SELECT
            c.id,
            c.customer_reference,
            c.customer_type,
            c.full_name,
            c.organisation_name,
            c.email,
            c.phone,
            c.state,
            c.city,
            c.status,

            (
                v_email IS NOT NULL
                AND c.email = v_email
            ) AS email_match,

            (
                v_phone IS NOT NULL
                AND c.phone = v_phone
            ) AS phone_match,

            (
                v_full_name IS NOT NULL
                AND private.normalise_customer_text(
                    c.full_name
                ) = v_full_name
            ) AS name_match,

            (
                v_organisation_name IS NOT NULL
                AND private.normalise_customer_text(
                    c.organisation_name
                ) = v_organisation_name
            ) AS organisation_match,

            (
                v_state IS NOT NULL
                AND private.normalise_customer_text(
                    c.state
                ) = v_state
            ) AS state_match,

            (
                v_city IS NOT NULL
                AND private.normalise_customer_text(
                    c.city
                ) = v_city
            ) AS city_match

        FROM public.customers AS c

        WHERE
            (
                p_exclude_customer_id IS NULL
                OR c.id <> p_exclude_customer_id
            )

            AND private.can_view_customer_full(c.id)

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
            )

    ),

    scored AS (

        SELECT
            ca.*,

            CASE

                WHEN ca.email_match
                    AND ca.phone_match
                THEN 4

                WHEN ca.email_match
                    OR ca.phone_match
                THEN 3

                WHEN ca.name_match
                    AND (
                        ca.state_match
                        OR ca.city_match
                    )
                THEN 2

                WHEN ca.organisation_match
                THEN 2

                WHEN ca.name_match
                THEN 1

                ELSE 0

            END AS score

        FROM candidates AS ca

    )

    SELECT
        s.id,
        s.customer_reference,
        s.customer_type,
        s.full_name,
        s.organisation_name,
        s.email,
        s.phone,
        s.state,
        s.city,
        s.status,

        CASE s.score

            WHEN 4 THEN 'very_strong'
            WHEN 3 THEN 'strong'
            WHEN 2 THEN 'moderate'
            WHEN 1 THEN 'weak'

            ELSE 'none'

        END::TEXT,

        s.score,

        array_remove(
            ARRAY[
                CASE
                    WHEN s.email_match
                    THEN 'email'
                END,

                CASE
                    WHEN s.phone_match
                    THEN 'phone'
                END,

                CASE
                    WHEN s.name_match
                    THEN 'full_name'
                END,

                CASE
                    WHEN s.organisation_match
                    THEN 'organisation_name'
                END,

                CASE
                    WHEN s.state_match
                    THEN 'state'
                END,

                CASE
                    WHEN s.city_match
                    THEN 'city'
                END
            ]::TEXT[],
            NULL
        )

    FROM scored AS s

    WHERE s.score > 0

    ORDER BY
        s.score DESC,
        s.customer_reference ASC

    LIMIT CASE WHEN private.is_super_admin() THEN NULL ELSE 50 END;

END;
$$;

CREATE FUNCTION public.get_customer_duplicate_review(
 p_customer_type TEXT, p_full_name TEXT, p_organisation_name TEXT DEFAULT NULL,
 p_email TEXT DEFAULT NULL, p_phone TEXT DEFAULT NULL, p_state TEXT DEFAULT NULL,
 p_city TEXT DEFAULT NULL, p_exclude_customer_id UUID DEFAULT NULL
) RETURNS JSONB LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_candidates JSONB; v_payload JSONB;
BEGIN
 IF NOT private.is_super_admin() THEN
  RAISE EXCEPTION 'Duplicate review is not authorised.' USING ERRCODE = '42501';
 END IF;
 SELECT COALESCE(jsonb_agg(to_jsonb(d) ORDER BY d.customer_id), '[]'::jsonb)
 INTO v_candidates FROM public.find_customer_duplicates(p_full_name,p_email,p_phone,p_organisation_name,p_state,p_city,p_exclude_customer_id) d;
 v_payload := jsonb_build_object('actor',auth.uid(),'type',lower(btrim(p_customer_type)),
 'name',private.normalise_customer_text(p_full_name),'organisation',private.normalise_customer_text(p_organisation_name),
 'email',NULLIF(lower(btrim(p_email)),''),'phone',private.normalise_customer_phone(p_phone),
 'state',private.normalise_customer_text(p_state),'city',private.normalise_customer_text(p_city),
 'exclude',p_exclude_customer_id,'candidates',v_candidates);
 RETURN jsonb_build_object('candidates',v_candidates,'match_count',jsonb_array_length(v_candidates),
 'review_token',encode(sha256(convert_to(v_payload::text,'UTF8')),'hex'));
END; $$;
REVOKE ALL ON FUNCTION public.get_customer_duplicate_review(TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,UUID) FROM PUBLIC,anon,authenticated,service_role,bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.get_customer_duplicate_review(TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,UUID) TO authenticated;


DROP FUNCTION public.approve_customer_registration(UUID,TIMESTAMPTZ,UUID,TEXT,TEXT);
DROP FUNCTION public.update_customer(UUID,TIMESTAMPTZ,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT);
DROP FUNCTION public.create_customer(TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT);
DROP FUNCTION private.require_duplicate_review(TEXT,TEXT,TEXT,TEXT,UUID,TEXT);


CREATE FUNCTION private.require_duplicate_review(
    p_full_name TEXT,
    p_email TEXT,
    p_phone TEXT,
    p_organisation_name TEXT,
    p_exclude_customer_id UUID,
    p_duplicate_review_reason TEXT,
    p_customer_type TEXT, p_state TEXT, p_city TEXT, p_duplicate_review_token TEXT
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
    v_snapshot JSONB;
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

    IF current_setting('transaction_isolation') <> 'read committed' THEN
        RAISE EXCEPTION 'Duplicate review requires read committed isolation.' USING ERRCODE = '40001';
    END IF;
    v_snapshot := public.get_customer_duplicate_review(p_customer_type,p_full_name,p_organisation_name,p_email,p_phone,p_state,p_city,p_exclude_customer_id);
    v_match_count := (v_snapshot->>'match_count')::BIGINT;
    IF p_duplicate_review_token IS NOT NULL AND p_duplicate_review_token IS DISTINCT FROM v_snapshot->>'review_token' THEN
        RAISE EXCEPTION 'Duplicate candidates changed. Review again.' USING ERRCODE = '40001';
    END IF;
    IF v_match_count > 0 AND p_duplicate_review_token IS NULL THEN
        RAISE EXCEPTION 'Duplicate review snapshot required.' USING ERRCODE = 'P0001';
    END IF;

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

CREATE FUNCTION public.create_customer(
    p_customer_type TEXT,
    p_full_name TEXT,
    p_source TEXT,
    p_organisation_name TEXT DEFAULT NULL,
    p_email TEXT DEFAULT NULL,
    p_phone TEXT DEFAULT NULL,
    p_state TEXT DEFAULT NULL,
    p_city TEXT DEFAULT NULL,
    p_duplicate_review_reason TEXT DEFAULT NULL,
    p_duplicate_review_token TEXT DEFAULT NULL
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
        p_duplicate_review_reason, p_customer_type, p_state, p_city, p_duplicate_review_token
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
    p_duplicate_review_reason TEXT DEFAULT NULL,
    p_duplicate_review_token TEXT DEFAULT NULL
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
            p_duplicate_review_reason, p_customer_type, p_state, p_city, p_duplicate_review_token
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

CREATE FUNCTION public.approve_customer_registration(
    p_request_id UUID,
    p_expected_updated_at TIMESTAMPTZ,
    p_existing_customer_id UUID DEFAULT NULL,
    p_review_notes TEXT DEFAULT NULL,
    p_duplicate_review_reason TEXT DEFAULT NULL,
    p_duplicate_review_token TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_request public.customer_registration_requests%ROWTYPE;
    v_customer public.customers%ROWTYPE;

    v_customer_id UUID;
    v_approval_method TEXT;
    v_actor_id UUID;
BEGIN

    IF NOT private.is_super_admin() THEN
        RAISE EXCEPTION
            'Registration approval is not authorised.'
            USING ERRCODE = '42501';
    END IF;

    v_actor_id := auth.uid();


    -- Coordinate with customer creation,
    -- identity updates and merging.

    PERFORM pg_advisory_xact_lock(20261130, 20);


    SELECT *
    INTO v_request
    FROM public.customer_registration_requests
    WHERE id = p_request_id
    FOR UPDATE;


    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Registration request not found.'
            USING ERRCODE = 'P0002';
    END IF;


    IF p_expected_updated_at IS NULL
        OR v_request.updated_at
            IS DISTINCT FROM p_expected_updated_at
    THEN
        RAISE EXCEPTION
            'Registration request has changed. Reload it.'
            USING ERRCODE = '40001';
    END IF;


    IF v_request.status <> 'under_review' THEN
        RAISE EXCEPTION
            'Only requests under review can be approved.'
            USING ERRCODE = '22023';
    END IF;


    -- Require a recorded administrative review.

    IF NULLIF(btrim(p_review_notes), '') IS NULL THEN
        RAISE EXCEPTION
            'Registration approval notes are required.'
            USING ERRCODE = '22023';
    END IF;


    -- Option A: Create a new customer.

    IF p_existing_customer_id IS NULL THEN

        v_customer_id := public.create_customer(
            v_request.customer_type,
            v_request.full_name,
            v_request.source,
            v_request.organisation_name,
            v_request.email,
            v_request.phone,
            v_request.state,
            v_request.city,
            p_duplicate_review_reason, p_duplicate_review_token
        );

        v_approval_method := 'new_customer';


    -- Option B: Link a verified existing customer.

    ELSE

        SELECT *
        INTO v_customer
        FROM public.customers
        WHERE id = p_existing_customer_id
        FOR UPDATE;


        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Existing customer not found.'
                USING ERRCODE = 'P0002';
        END IF;


        IF v_customer.status = 'archived'
            OR v_customer.merged_into_customer_id
                IS NOT NULL
        THEN
            RAISE EXCEPTION
                'Archived or merged customers cannot be linked.'
                USING ERRCODE = '22023';
        END IF;


        IF v_customer.customer_type
            IS DISTINCT FROM v_request.customer_type
        THEN
            RAISE EXCEPTION
                'Customer types do not match.'
                USING ERRCODE = '22023';
        END IF;


        v_customer_id := v_customer.id;
        v_approval_method := 'existing_customer';

    END IF;


    -- Establish the approved departmental relationship.

    PERFORM public.assign_customer_department(
        v_customer_id,
        v_request.department
    );


    -- Complete the registration request.

    UPDATE public.customer_registration_requests
    SET
        status = 'approved',
        customer_id = v_customer_id,
        reviewed_by = v_actor_id,
        reviewed_at = now(),
        review_notes = btrim(p_review_notes)
    WHERE id = p_request_id;


    PERFORM private.write_audit_log(
        'REGISTRATION_REQUEST_APPROVED',
        'customer_registration_request',
        p_request_id,
        jsonb_build_object(
            'customer_id', v_customer_id,
            'department', v_request.department,
            'approval_method', v_approval_method,
            'previous_status', 'under_review',
            'new_status', 'approved'
        )
    );

    RETURN v_customer_id;

END;
$$;

CREATE OR REPLACE FUNCTION public.change_customer_status(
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


    PERFORM pg_advisory_xact_lock(20261130, 20);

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

CREATE OR REPLACE FUNCTION public.archive_customer(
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


    PERFORM pg_advisory_xact_lock(20261130, 20);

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

CREATE OR REPLACE FUNCTION public.restore_customer(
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


    PERFORM pg_advisory_xact_lock(20261130, 20);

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

REVOKE ALL ON FUNCTION private.require_duplicate_review(TEXT,TEXT,TEXT,TEXT,UUID,TEXT,TEXT,TEXT,TEXT,TEXT) FROM PUBLIC,anon,authenticated,service_role,bynatek_enquiry_gateway;

REVOKE ALL ON FUNCTION public.create_customer(TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT) FROM PUBLIC,anon,authenticated,service_role,bynatek_enquiry_gateway;

GRANT EXECUTE ON FUNCTION public.create_customer(TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT) TO authenticated;

REVOKE ALL ON FUNCTION public.update_customer(UUID,TIMESTAMPTZ,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT) FROM PUBLIC,anon,authenticated,service_role,bynatek_enquiry_gateway;

GRANT EXECUTE ON FUNCTION public.update_customer(UUID,TIMESTAMPTZ,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT) TO authenticated;

REVOKE ALL ON FUNCTION public.approve_customer_registration(UUID,TIMESTAMPTZ,UUID,TEXT,TEXT,TEXT) FROM PUBLIC,anon,authenticated,service_role,bynatek_enquiry_gateway;

GRANT EXECUTE ON FUNCTION public.approve_customer_registration(UUID,TIMESTAMPTZ,UUID,TEXT,TEXT,TEXT) TO authenticated;

COMMIT;
