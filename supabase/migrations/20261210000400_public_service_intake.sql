BEGIN;

CREATE FUNCTION public.list_public_service_catalogue(p_department text)
RETURNS TABLE (
    id uuid,
    slug text,
    title text,
    description text,
    features text[],
    form_template text,
    form_version integer,
    delivery_modes text[]
)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
    SELECT s.id, s.slug, s.name, s.description, s.features, s.form_template, s.form_version, s.delivery_modes
    FROM public.service_catalog s JOIN public.service_categories c
      ON c.id = s.category_id AND c.department = s.department
    WHERE s.department = p_department AND s.status = 'published' AND c.is_active
        AND s.form_version = 1
    ORDER BY c.display_order, s.display_order, s.name, s.id;
$$;

CREATE FUNCTION public.submit_public_service_request(
    p_submission_id uuid,
    p_service_id uuid,
    p_department text,
    p_template text,
    p_version integer,
    p_customer_type text,
    p_full_name text,
    p_organisation_name text,
    p_email text,
    p_phone text,
    p_description text,
    p_focus text,
    p_delivery_mode text,
    p_state text,
    p_city text,
    p_privacy boolean,
    p_email_digest text,
    p_phone_digest text
)
RETURNS text
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
    service public.service_catalog%ROWTYPE;
    existing public.service_requests%ROWTYPE;
    request_id uuid := gen_random_uuid();
    details jsonb;
    email text := nullif(lower(btrim(p_email)), '');
    phone text;
    full_name text := btrim(p_full_name);
    organisation text := nullif(btrim(p_organisation_name), '');
    description text := btrim(p_description);
    focus text := btrim(p_focus);
    state text := nullif(btrim(p_state), '');
    city text := nullif(btrim(p_city), '');
BEGIN
    IF session_user <> 'bynatek_enquiry_gateway' THEN
        RAISE EXCEPTION 'Denied' USING ERRCODE = '42501';
    END IF;

    phone := private.normalise_customer_phone(p_phone);

    IF p_submission_id IS NULL OR p_service_id IS NULL OR p_privacy IS DISTINCT FROM true
        OR p_department IS NULL OR p_department NOT IN ('professional_services', 'it_solutions')
        OR p_version IS DISTINCT FROM 1 OR p_template IS NULL
        OR p_customer_type IS NULL OR p_customer_type NOT IN ('individual', 'organisation')
        OR (p_customer_type = 'organisation') IS DISTINCT FROM (organisation IS NOT NULL)
        OR char_length(organisation) > 200
        OR full_name IS NULL OR char_length(full_name) NOT BETWEEN 1 AND 150
        OR description IS NULL OR char_length(description) NOT BETWEEN 1 AND 5000
        OR focus IS NULL OR char_length(focus) NOT BETWEEN 1 AND 500
        OR p_delivery_mode IS NULL OR p_delivery_mode NOT IN ('remote', 'onsite', 'either')
        OR (p_delivery_mode = 'onsite' AND (state IS NULL OR city IS NULL))
        OR char_length(state) > 100 OR char_length(city) > 100
        OR (email IS NULL AND phone IS NULL)
        OR (email IS NOT NULL AND (char_length(email) > 254 OR email !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'))
        OR (email IS NOT NULL) IS DISTINCT FROM (p_email_digest IS NOT NULL)
        OR (phone IS NOT NULL) IS DISTINCT FROM (p_phone_digest IS NOT NULL)
        OR (p_email_digest IS NOT NULL AND p_email_digest !~ '^[0-9a-f]{64}$')
        OR (p_phone_digest IS NOT NULL AND p_phone_digest !~ '^[0-9a-f]{64}$')
    THEN
        RAISE EXCEPTION 'Invalid request details' USING ERRCODE = '22023';
    END IF;

    details := jsonb_build_object('focus', focus);
    PERFORM pg_advisory_xact_lock(20261201, 71);
    PERFORM private.lock_service_integrity();

    SELECT * INTO existing FROM public.service_requests WHERE submission_id = p_submission_id;
    IF FOUND THEN
        IF existing.source = 'public_form' AND ROW(
            existing.service_id, existing.department, existing.form_template, existing.form_version,
            existing.submitted_customer_type, existing.submitted_full_name, existing.submitted_organisation_name,
            existing.submitted_email, existing.submitted_phone, existing.description, existing.request_details,
            existing.delivery_mode, existing.delivery_state, existing.delivery_city
        ) IS NOT DISTINCT FROM ROW(
            p_service_id, p_department, p_template, p_version, p_customer_type, full_name, organisation,
            email, phone, description, details, p_delivery_mode, state, city
        ) THEN
            RETURN 'accepted';
        END IF;
        RETURN 'conflict';
    END IF;

    SELECT s.* INTO service FROM public.service_catalog s JOIN public.service_categories c
        ON c.id = s.category_id AND c.department = s.department
    WHERE s.id = p_service_id AND s.department = p_department AND s.status = 'published'
        AND c.is_active AND s.form_template = p_template AND s.form_version = p_version;
    IF NOT FOUND THEN RETURN 'unavailable'; END IF;

    IF NOT (p_delivery_mode = ANY(service.delivery_modes)
        OR (p_delivery_mode = 'either' AND cardinality(service.delivery_modes) = 2)) THEN
        RAISE EXCEPTION 'Unsupported delivery method' USING ERRCODE = '22023';
    END IF;

    IF EXISTS (
        SELECT 1 FROM private.enquiry_rate_events
        WHERE kind = 'contact' AND digest IN (p_email_digest, p_phone_digest)
            AND created_at >= clock_timestamp() - interval '1 hour'
        GROUP BY digest HAVING count(*) >= 3
    ) THEN
        RETURN 'limited';
    END IF;

    INSERT INTO public.service_requests (
        id, request_reference, submission_id, department, service_id,
        submitted_customer_type, submitted_full_name, submitted_organisation_name,
        submitted_email, submitted_phone, description, form_template, form_version,
        request_details, delivery_mode, delivery_state, delivery_city,
        privacy_notice_version, privacy_acknowledged_at, source
    ) VALUES (
        request_id, 'SR-' || upper(replace(request_id::text, '-', '')), p_submission_id,
        service.department, service.id, p_customer_type, full_name, organisation,
        email, phone, description, service.form_template, service.form_version,
        details, p_delivery_mode, state, city, 'development-2026-12-10', clock_timestamp(), 'public_form'
    );

    INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, details)
    VALUES (NULL, 'SERVICE_REQUEST_CREATED', 'service_request', request_id,
        jsonb_build_object('module', 'services', 'source', 'public_form', 'department', service.department));

    INSERT INTO private.enquiry_rate_events (kind, digest)
    SELECT DISTINCT 'contact', digest FROM unnest(ARRAY[p_email_digest, p_phone_digest]) digest
    WHERE digest IS NOT NULL;
    RETURN 'accepted';
END;
$$;

REVOKE ALL ON FUNCTION public.list_public_service_catalogue(text)
FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.list_public_service_catalogue(text) TO anon, authenticated, bynatek_enquiry_gateway;

REVOKE ALL ON FUNCTION public.submit_public_service_request(uuid, uuid, text, text, integer, text, text, text, text, text, text, text, text, text, text, boolean, text, text)
FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.submit_public_service_request(uuid, uuid, text, text, integer, text, text, text, text, text, text, text, text, text, text, boolean, text, text)
TO bynatek_enquiry_gateway;

COMMIT;
