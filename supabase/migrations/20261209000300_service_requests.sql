
BEGIN;

CREATE TABLE public.service_requests (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),

    request_reference text NOT NULL UNIQUE
        CHECK (
            char_length(request_reference) BETWEEN 3 AND 60
            AND request_reference ~ '^[A-Z0-9]+(-[A-Z0-9]+)*$'
        ),

    submission_id uuid NOT NULL UNIQUE
        DEFAULT gen_random_uuid(),

    department text NOT NULL
        CHECK (
            department IN (
                'professional_services',
                'it_solutions'
            )
        ),

    service_id uuid NOT NULL,

    customer_id uuid
        REFERENCES public.customers(id)
        ON DELETE RESTRICT,

    customer_registration_request_id uuid
        REFERENCES public.customer_registration_requests(id)
        ON DELETE RESTRICT,

    submitted_customer_type text NOT NULL
        CHECK (
            submitted_customer_type IN (
                'individual',
                'organisation'
            )
        ),

    submitted_full_name text NOT NULL
        CHECK (
            submitted_full_name = btrim(submitted_full_name)
            AND char_length(submitted_full_name)
                BETWEEN 1 AND 150
        ),

    submitted_organisation_name text,

    submitted_email text
        CHECK (
            submitted_email IS NULL
            OR (
                char_length(submitted_email) <= 254
                AND submitted_email =
                    lower(btrim(submitted_email))
                AND submitted_email ~
                    '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'
            )
        ),

    submitted_phone text
        CHECK (
            submitted_phone IS NULL
            OR submitted_phone ~ '^\+[1-9][0-9]{7,14}$'
        ),

    description text NOT NULL
        CHECK (
            char_length(btrim(description))
                BETWEEN 1 AND 5000
        ),

    form_template text NOT NULL
        CHECK (
            form_template IN (
                'data-analytics',
                'research-support',
                'business-registration',
                'business-consultancy',
                'computer-support',
                'networking',
                'web-solutions',
                'it-consultancy'
            )
        ),

    form_version integer NOT NULL DEFAULT 1
        CHECK (form_version > 0),

    request_details jsonb NOT NULL DEFAULT '{}'::jsonb
        CHECK (
            jsonb_typeof(request_details) = 'object'
            AND octet_length(request_details::text) <= 16384
        ),

    delivery_mode text NOT NULL
        CHECK (
            delivery_mode IN (
                'remote',
                'onsite',
                'either'
            )
        ),

    delivery_state text
        CHECK (
            delivery_state IS NULL
            OR char_length(btrim(delivery_state))
                BETWEEN 1 AND 100
        ),

    delivery_city text
        CHECK (
            delivery_city IS NULL
            OR char_length(btrim(delivery_city))
                BETWEEN 1 AND 100
        ),

    preferred_date date,

    estimated_budget numeric(14,2)
        CHECK (estimated_budget >= 0),

    privacy_notice_version text NOT NULL
        CHECK (
            char_length(btrim(privacy_notice_version))
                BETWEEN 1 AND 100
        ),

    privacy_acknowledged_at timestamptz NOT NULL,

    source text NOT NULL
        CHECK (
            source IN (
                'public_form',
                'staff_manual'
            )
        ),

    status text NOT NULL DEFAULT 'submitted'
        CHECK (
            status IN (
                'submitted',
                'under_review',
                'awaiting_customer',
                'quotation_pending',
                'quoted',
                'accepted',
                'in_progress',
                'on_hold',
                'completed',
                'closed',
                'rejected',
                'cancelled'
            )
        ),

    assigned_to uuid
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    created_by uuid
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    reviewed_by uuid
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    reviewed_at timestamptz,

    completed_at timestamptz,

    closed_by uuid
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    closed_at timestamptz,

    status_reason text
        CHECK (
            status_reason IS NULL
            OR char_length(btrim(status_reason))
                BETWEEN 1 AND 2000
        ),

    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT service_requests_catalogue_fkey
        FOREIGN KEY (service_id, department)
        REFERENCES public.service_catalog(id, department)
        ON DELETE RESTRICT,

    CONSTRAINT service_requests_contact_check
        CHECK (
            submitted_email IS NOT NULL
            OR submitted_phone IS NOT NULL
        ),

    CONSTRAINT service_requests_organisation_check
        CHECK (
            (
                submitted_customer_type = 'individual'
                AND submitted_organisation_name IS NULL
            )
            OR (
                submitted_customer_type = 'organisation'
                AND submitted_organisation_name IS NOT NULL
                AND char_length(
                    btrim(submitted_organisation_name)
                ) BETWEEN 1 AND 200
            )
        ),

    CONSTRAINT service_requests_onsite_location_check
        CHECK (
            delivery_mode <> 'onsite'
            OR (
                delivery_state IS NOT NULL
                AND delivery_city IS NOT NULL
            )
        ),

    CONSTRAINT service_requests_source_actor_check
        CHECK (
            (
                source = 'public_form'
                AND created_by IS NULL
            )
            OR (
                source = 'staff_manual'
                AND created_by IS NOT NULL
            )
        ),

    CONSTRAINT service_requests_review_check
        CHECK (
            (reviewed_by IS NULL) =
            (reviewed_at IS NULL)
        ),

    CONSTRAINT service_requests_customer_required_check
        CHECK (
            status NOT IN (
                'quotation_pending',
                'quoted',
                'accepted',
                'in_progress',
                'completed',
                'closed'
            )
            OR customer_id IS NOT NULL
        ),

    CONSTRAINT service_requests_completion_check
        CHECK (
            status NOT IN ('completed', 'closed')
            OR completed_at IS NOT NULL
        ),

    CONSTRAINT service_requests_closure_check
        CHECK (
            (closed_by IS NULL) = (closed_at IS NULL)
            AND (
                status <> 'closed'
                OR closed_at IS NOT NULL
            )
        ),

    CONSTRAINT service_requests_status_transition_reason_check
        CHECK (
            status NOT IN (
                'rejected',
                'cancelled',
                'on_hold'
            )
            OR status_reason IS NOT NULL
        )
);

CREATE INDEX service_requests_department_status_idx
    ON public.service_requests(
        department, status, created_at DESC
    );

CREATE INDEX service_requests_customer_idx
    ON public.service_requests(customer_id);

CREATE INDEX service_requests_registration_idx
    ON public.service_requests(
        customer_registration_request_id
    );

CREATE INDEX service_requests_service_idx
    ON public.service_requests(service_id, department);

CREATE INDEX service_requests_assigned_to_idx
    ON public.service_requests(assigned_to);

CREATE TRIGGER service_requests_updated_at
    BEFORE UPDATE ON public.service_requests
    FOR EACH ROW
    EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.service_requests
    ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.service_requests
    FROM PUBLIC, anon, authenticated,
         service_role, bynatek_enquiry_gateway;

COMMENT ON TABLE public.service_requests IS
    'Shared Professional Services and IT Solutions request records.';

COMMENT ON COLUMN public.service_requests.request_details IS
    'Versioned service-specific requirements; validated by controlled submission operations.';

COMMENT ON COLUMN public.service_requests.customer_id IS
    'Canonical customer identity assigned after authorised review.';

COMMIT;
