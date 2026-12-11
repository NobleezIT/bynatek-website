BEGIN;

ALTER TABLE public.customer_registration_requests
    ADD COLUMN submission_key uuid,
    ADD COLUMN submission_fingerprint bytea,
    ADD CONSTRAINT registration_submission_key_pair
        CHECK ((submission_key IS NULL) = (submission_fingerprint IS NULL)),
    ADD CONSTRAINT registration_submission_key_unique UNIQUE (requested_by, submission_key);

CREATE FUNCTION public.resolve_staff_customer_registration(
    p_submission_key uuid,
    p_customer_type text,
    p_full_name text,
    p_source text,
    p_department text,
    p_organisation_name text DEFAULT NULL,
    p_email text DEFAULT NULL,
    p_phone text DEFAULT NULL,
    p_state text DEFAULT NULL,
    p_city text DEFAULT NULL,
    p_enquiry_id uuid DEFAULT NULL,
    p_customer_reference text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_actor uuid := auth.uid();
    v_department text := lower(btrim(p_department));
    v_reference text := nullif(upper(btrim(p_customer_reference)), '');
    v_fingerprint bytea;
    v_request public.customer_registration_requests%ROWTYPE;
    v_customer public.customers%ROWTYPE;
    v_request_id uuid;
    v_customer_id uuid;
    v_exception text;
    v_method text;
BEGIN
    IF private.can_create_department_customer(v_department) IS NOT TRUE THEN
        RAISE EXCEPTION 'Registration submission is not authorised.' USING ERRCODE = '42501';
    END IF;
    IF p_submission_key IS NULL THEN
        RAISE EXCEPTION 'Submission key is required.' USING ERRCODE = '22023';
    END IF;
    IF current_setting('transaction_isolation') <> 'read committed' THEN
        RAISE EXCEPTION 'Registration requires read committed isolation.' USING ERRCODE = '25000';
    END IF;

    -- Share the identity lock with duplicate checking, lifecycle and merge.
    PERFORM pg_advisory_xact_lock(20261130, 20);

    v_fingerprint := sha256(convert_to(jsonb_build_array(
        lower(btrim(p_customer_type)), btrim(p_full_name), lower(btrim(p_source)),
        v_department, nullif(btrim(p_organisation_name), ''), nullif(lower(btrim(p_email)), ''),
        private.normalise_customer_phone(p_phone), nullif(btrim(p_state), ''),
        nullif(btrim(p_city), ''), p_enquiry_id, v_reference
    )::text, 'UTF8'));

    SELECT * INTO v_request
    FROM public.customer_registration_requests
    WHERE requested_by = v_actor AND submission_key = p_submission_key
    FOR UPDATE;

    IF FOUND THEN
        IF v_request.submission_fingerprint IS DISTINCT FROM v_fingerprint THEN
            RAISE EXCEPTION 'This submission key was already used.' USING ERRCODE = '40001';
        END IF;
        RETURN jsonb_build_object('request_id', v_request.id, 'status', v_request.status);
    END IF;

    v_request_id := public.submit_customer_registration(
        p_customer_type, p_full_name, p_source, v_department, p_organisation_name,
        p_email, p_phone, p_state, p_city, p_enquiry_id
    );
    SELECT * INTO STRICT v_request FROM public.customer_registration_requests WHERE id = v_request_id;

    UPDATE public.customer_registration_requests
    SET submission_key = p_submission_key, submission_fingerprint = v_fingerprint
    WHERE id = v_request.id;

    IF v_request.enquiry_id IS NOT NULL OR v_request.source NOT IN ('manual', 'walk_in') THEN
        v_exception := 'intake_requires_identity_review';
    ELSIF v_reference IS NOT NULL THEN
        -- The reference is an explicit staff selection. Existing departmental
        -- membership is required even for super administrators on this path.
        SELECT * INTO v_customer FROM public.customers
        WHERE customer_reference = v_reference
          AND status IN ('prospect', 'active') AND merged_into_customer_id IS NULL
        FOR UPDATE;

        IF FOUND AND v_customer.customer_type = v_request.customer_type
            AND private.normalise_customer_text(v_customer.full_name)
                = private.normalise_customer_text(v_request.full_name)
            AND private.normalise_customer_text(v_customer.organisation_name)
                IS NOT DISTINCT FROM private.normalise_customer_text(v_request.organisation_name)
            AND (v_request.email IS NULL OR v_request.email IS NOT DISTINCT FROM v_customer.email)
            AND (v_request.phone IS NULL OR v_request.phone IS NOT DISTINCT FROM v_customer.phone)
            AND (v_request.state IS NULL OR v_customer.state IS NULL OR
                private.normalise_customer_text(v_request.state) = private.normalise_customer_text(v_customer.state))
            AND (v_request.city IS NULL OR v_customer.city IS NULL OR
                private.normalise_customer_text(v_request.city) = private.normalise_customer_text(v_customer.city))
        THEN
            PERFORM 1 FROM public.customer_departments
            WHERE customer_id = v_customer.id AND department = v_department AND is_active
            FOR UPDATE;

            IF FOUND THEN
                v_customer_id := v_customer.id;
                v_method := 'staff_selected_existing_customer';
            END IF;
        END IF;

        IF v_customer_id IS NULL THEN
            v_exception := 'canonical_selection_requires_review';
        END IF;
    END IF;

    IF v_exception IS NULL AND EXISTS (
        SELECT 1 FROM public.customers AS c
        WHERE c.id IS DISTINCT FROM v_customer_id
          AND (
              c.email = v_request.email OR c.phone = v_request.phone
              OR private.normalise_customer_text(c.full_name)
                  = private.normalise_customer_text(v_request.full_name)
              OR private.normalise_customer_text(c.organisation_name)
                  = private.normalise_customer_text(v_request.organisation_name)
          )
    ) THEN
        v_exception := 'possible_duplicate';
    END IF;

    IF v_exception IS NOT NULL THEN
        INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, details)
        VALUES (v_actor, 'REGISTRATION_REQUEST_EXCEPTION', 'customer_registration_request', v_request.id,
            jsonb_build_object('department', v_department, 'reason', v_exception)
        );
        RETURN jsonb_build_object('request_id', v_request.id, 'status', 'pending');
    END IF;

    IF v_customer_id IS NULL THEN
        -- Scoped creation of a fresh prospect is allowed only for the request's
        -- authorised department. No existing customer or membership is changed.
        INSERT INTO public.customers (
            customer_type, full_name, organisation_name, email, phone, state, city,
            source, status, created_by, updated_by
        ) VALUES (
            v_request.customer_type, v_request.full_name, v_request.organisation_name,
            v_request.email, v_request.phone, v_request.state, v_request.city,
            v_request.source, 'prospect', v_actor, v_actor
        ) RETURNING * INTO v_customer;
        v_customer_id := v_customer.id;
        v_method := 'automatic_new_customer';

        PERFORM private.write_audit_log(
            'CUSTOMER_CREATED', 'customer', v_customer_id,
            jsonb_build_object('customer_reference', v_customer.customer_reference,
                'customer_type', v_customer.customer_type, 'source', v_customer.source,
                'status', v_customer.status)
        );

        INSERT INTO public.customer_departments (customer_id, department, assigned_by)
        VALUES (v_customer_id, v_department, v_actor);

        PERFORM private.write_audit_log(
            'CUSTOMER_DEPARTMENT_ASSIGNED', 'customer_department', v_customer_id,
            jsonb_build_object('customer_reference', v_customer.customer_reference,
                'department', v_department, 'is_active', true)
        );
    END IF;

    UPDATE public.customer_registration_requests
    SET status = 'approved', customer_id = v_customer_id, reviewed_by = v_actor, reviewed_at = now()
    WHERE id = v_request.id;

    PERFORM private.write_audit_log(
        'REGISTRATION_REQUEST_APPROVED', 'customer_registration_request', v_request.id,
        jsonb_build_object('customer_id', v_customer_id, 'department', v_department,
            'approval_method', v_method, 'previous_status', 'pending', 'new_status', 'approved')
    );
    RETURN jsonb_build_object('request_id', v_request.id, 'status', 'approved');
END;
$$;

REVOKE ALL ON FUNCTION public.resolve_staff_customer_registration(
    uuid, text, text, text, text, text, text, text, text, text, uuid, text
) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.resolve_staff_customer_registration(
    uuid, text, text, text, text, text, text, text, text, text, uuid, text
) TO authenticated;

CREATE FUNCTION public.decide_customer_registration_exception(
    p_request_id uuid,
    p_expected_updated_at timestamptz,
    p_review_notes text,
    p_approve boolean,
    p_existing_customer_id uuid DEFAULT NULL,
    p_duplicate_review_reason text DEFAULT NULL,
    p_duplicate_review_token text DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_request public.customer_registration_requests%ROWTYPE;
    v_snapshot jsonb;
BEGIN
    IF private.is_super_admin() IS NOT TRUE THEN
        RAISE EXCEPTION 'Registration review is not authorised.' USING ERRCODE = '42501';
    END IF;
    IF p_approve IS NULL THEN
        RAISE EXCEPTION 'Review decision is required.' USING ERRCODE = '22023';
    END IF;
    IF current_setting('transaction_isolation') <> 'read committed' THEN
        RAISE EXCEPTION 'Registration requires read committed isolation.' USING ERRCODE = '25000';
    END IF;
    PERFORM pg_advisory_xact_lock(20261130, 20);
    SELECT * INTO v_request FROM public.customer_registration_requests
    WHERE id = p_request_id FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Registration request not found.' USING ERRCODE = 'P0002';
    END IF;
    IF p_expected_updated_at IS NULL OR v_request.updated_at IS DISTINCT FROM p_expected_updated_at THEN
        RAISE EXCEPTION 'Registration request has changed. Reload it.' USING ERRCODE = '40001';
    END IF;

    IF p_approve THEN
        v_snapshot := public.get_customer_duplicate_review(
            v_request.customer_type, v_request.full_name, v_request.organisation_name,
            v_request.email, v_request.phone, v_request.state, v_request.city
        );
        IF p_duplicate_review_token IS NULL
            OR p_duplicate_review_token IS DISTINCT FROM v_snapshot->>'review_token'
        THEN
            RAISE EXCEPTION 'Duplicate review changed or is missing.' USING ERRCODE = '40001';
        END IF;
        IF p_existing_customer_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM jsonb_array_elements(v_snapshot->'candidates') AS candidate
            WHERE candidate->>'customer_id' = p_existing_customer_id::text
              AND candidate->>'customer_status' IN ('prospect', 'active')
        ) THEN
            RAISE EXCEPTION 'Selected customer is unavailable for exception review.' USING ERRCODE = '22023';
        END IF;
    END IF;

    IF v_request.status = 'pending' THEN
        PERFORM public.start_customer_registration_review(v_request.id, v_request.updated_at);
        SELECT updated_at INTO v_request.updated_at
        FROM public.customer_registration_requests WHERE id = v_request.id;
    END IF;

    IF p_approve THEN
        RETURN public.approve_customer_registration(v_request.id, v_request.updated_at,
            p_existing_customer_id, p_review_notes, p_duplicate_review_reason, p_duplicate_review_token);
    END IF;
    RETURN public.reject_customer_registration(v_request.id, v_request.updated_at, p_review_notes);
END;
$$;

REVOKE ALL ON FUNCTION public.decide_customer_registration_exception(
    uuid, timestamptz, text, boolean, uuid, text, text
) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.decide_customer_registration_exception(
    uuid, timestamptz, text, boolean, uuid, text, text
) TO authenticated;

CREATE OR REPLACE FUNCTION public.list_customer_registration_requests(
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
            'review_required',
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
        OR (v_status = 'review_required' AND r.status IN ('pending', 'under_review'))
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

COMMIT;
