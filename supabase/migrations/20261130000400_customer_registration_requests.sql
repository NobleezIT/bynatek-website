BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- Step 20.4.5: Customer Registration Requests
-- =====================================================

CREATE TABLE public.customer_registration_requests (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    customer_type TEXT NOT NULL,

    full_name TEXT NOT NULL,

    organisation_name TEXT,

    email TEXT,

    phone TEXT,

    state TEXT,

    city TEXT,

    source TEXT NOT NULL,

    department TEXT NOT NULL,

    enquiry_id UUID
        REFERENCES public.contact_enquiries(id)
        ON DELETE RESTRICT,

    status TEXT NOT NULL DEFAULT 'pending',

    requested_by UUID NOT NULL
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    reviewed_by UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    reviewed_at TIMESTAMPTZ,

    review_notes TEXT,

    customer_id UUID
        REFERENCES public.customers(id)
        ON DELETE RESTRICT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),


    -- 1. Customer identity validation

    CONSTRAINT registration_requests_type_check
        CHECK (
            customer_type IN (
                'individual',
                'organisation'
            )
        ),

    CONSTRAINT registration_requests_full_name_check
        CHECK (
            full_name = btrim(full_name)
            AND char_length(full_name) BETWEEN 1 AND 150
        ),

    CONSTRAINT registration_requests_organisation_check
        CHECK (
            (
                customer_type = 'individual'
                AND organisation_name IS NULL
            )
            OR
            (
                customer_type = 'organisation'
                AND organisation_name IS NOT NULL
                AND organisation_name = btrim(organisation_name)
                AND char_length(organisation_name)
                    BETWEEN 1 AND 200
            )
        ),

    CONSTRAINT registration_requests_email_check
        CHECK (
            email IS NULL
            OR (
                char_length(email) <= 254
                AND email = lower(btrim(email))
                AND email ~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'
            )
        ),

    CONSTRAINT registration_requests_phone_check
        CHECK (
            phone IS NULL
            OR phone ~ '^\+[1-9][0-9]{7,14}$'
        ),

    CONSTRAINT registration_requests_contact_check
        CHECK (
            email IS NOT NULL
            OR phone IS NOT NULL
        ),


    -- 2. Location validation

    CONSTRAINT registration_requests_state_check
        CHECK (
            state IS NULL
            OR (
                state = btrim(state)
                AND char_length(state) BETWEEN 1 AND 100
            )
        ),

    CONSTRAINT registration_requests_city_check
        CHECK (
            city IS NULL
            OR (
                city = btrim(city)
                AND char_length(city) BETWEEN 1 AND 100
            )
        ),


    -- 3. Source and department validation

    CONSTRAINT registration_requests_source_check
        CHECK (
            source IN (
                'contact_form',
                'academy',
                'professional_services',
                'it_solutions',
                'find_an_expert',
                'whatsapp',
                'phone',
                'email',
                'walk_in',
                'referral',
                'manual',
                'other'
            )
        ),

    CONSTRAINT registration_requests_department_check
        CHECK (
            department IN (
                'academy',
                'professional_services',
                'it_solutions',
                'find_an_expert'
            )
        ),


    -- 4. Registration workflow validation

    CONSTRAINT registration_requests_status_check
        CHECK (
            status IN (
                'pending',
                'under_review',
                'approved',
                'rejected',
                'cancelled'
            )
        ),

    CONSTRAINT registration_requests_review_notes_check
        CHECK (
            review_notes IS NULL
            OR (
                review_notes = btrim(review_notes)
                AND char_length(review_notes)
                    BETWEEN 1 AND 2000
            )
        ),

    CONSTRAINT registration_requests_review_pair_check
        CHECK (
            (
                reviewed_by IS NULL
                AND reviewed_at IS NULL
            )
            OR
            (
                reviewed_by IS NOT NULL
                AND reviewed_at IS NOT NULL
            )
        ),

    CONSTRAINT registration_requests_pending_check
        CHECK (
            status <> 'pending'
            OR (
                reviewed_by IS NULL
                AND reviewed_at IS NULL
                AND review_notes IS NULL
            )
        ),

    CONSTRAINT registration_requests_review_check
        CHECK (
            status NOT IN ('approved', 'rejected')
            OR (
                reviewed_by IS NOT NULL
                AND reviewed_at IS NOT NULL
            )
        ),

    CONSTRAINT registration_requests_rejection_check
        CHECK (
            status <> 'rejected'
            OR review_notes IS NOT NULL
        ),

    CONSTRAINT registration_requests_customer_check
        CHECK (
            (
                status = 'approved'
                AND customer_id IS NOT NULL
            )
            OR
            (
                status <> 'approved'
                AND customer_id IS NULL
            )
        ),

    CONSTRAINT registration_requests_review_date_check
        CHECK (
            reviewed_at IS NULL
            OR reviewed_at >= created_at
        )
);


-- 5. Immediate security lockdown

ALTER TABLE public.customer_registration_requests
    ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.customer_registration_requests
FROM PUBLIC, anon, authenticated;


-- 6. Documentation

COMMENT ON TABLE public.customer_registration_requests IS
    'Departmental customer registration requests awaiting authorised verification.';

COMMENT ON COLUMN public.customer_registration_requests.requested_by IS
    'Staff member responsible for submitting the registration request.';

COMMENT ON COLUMN public.customer_registration_requests.reviewed_by IS
    'Authorised administrator responsible for reviewing the request.';

COMMENT ON COLUMN public.customer_registration_requests.review_notes IS
    'Restricted internal review notes, not exposed to departmental requesters.';

COMMENT ON COLUMN public.customer_registration_requests.customer_id IS
    'Verified customer record associated with an approved registration request.';

COMMENT ON COLUMN public.customer_registration_requests.enquiry_id IS
    'Optional originating contact enquiry.';

COMMIT;