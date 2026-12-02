BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- Step 20.4.4: Contact Enquiries
-- =====================================================


-- 1. Enquiry reference sequence

CREATE SEQUENCE public.enquiry_reference_seq
    AS BIGINT
    START WITH 1
    INCREMENT BY 1
    MINVALUE 1
    NO CYCLE;

REVOKE ALL ON SEQUENCE public.enquiry_reference_seq
FROM PUBLIC, anon, authenticated;


-- 2. Enquiry reference generation

CREATE FUNCTION private.generate_enquiry_reference()
RETURNS TEXT
LANGUAGE plpgsql
VOLATILE
SET search_path = ''
AS $$
DECLARE
    reference_number TEXT;
BEGIN
    reference_number := nextval(
        'public.enquiry_reference_seq'::regclass
    )::TEXT;

    RETURN 'BYN-ENQ-' ||
        lpad(
            reference_number,
            greatest(6, char_length(reference_number)),
            '0'
        );
END;
$$;

REVOKE ALL ON FUNCTION private.generate_enquiry_reference()
FROM PUBLIC, anon, authenticated;


-- 3. Contact enquiries table

CREATE TABLE public.contact_enquiries (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    enquiry_reference TEXT NOT NULL UNIQUE
        DEFAULT private.generate_enquiry_reference(),

    customer_id UUID
        REFERENCES public.customers(id)
        ON DELETE RESTRICT,

    full_name TEXT NOT NULL,

    email TEXT,

    phone TEXT,

    category TEXT NOT NULL,

    subject TEXT NOT NULL,

    message TEXT NOT NULL,

    source TEXT NOT NULL,

    department TEXT,

    assigned_to UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    assigned_by UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    assigned_at TIMESTAMPTZ,

    status TEXT NOT NULL DEFAULT 'new',

    resolution_summary TEXT,

    created_by UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    updated_by UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    resolved_at TIMESTAMPTZ,

    resolved_by UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    closed_at TIMESTAMPTZ,

    closed_by UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    privacy_acknowledged_at TIMESTAMPTZ,

    privacy_notice_version TEXT,

    submission_id UUID UNIQUE,


    -- Identity validation

    CONSTRAINT contact_enquiries_full_name_check
        CHECK (
            full_name = btrim(full_name)
            AND char_length(full_name) BETWEEN 1 AND 150
        ),

    CONSTRAINT contact_enquiries_email_check
        CHECK (
            email IS NULL
            OR (
                char_length(email) <= 254
                AND email = lower(btrim(email))
                AND email ~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'
            )
        ),

    CONSTRAINT contact_enquiries_phone_check
        CHECK (
            phone IS NULL
            OR phone ~ '^\+[1-9][0-9]{7,14}$'
        ),

    CONSTRAINT contact_enquiries_contact_check
        CHECK (
            email IS NOT NULL
            OR phone IS NOT NULL
        ),


    -- Enquiry content validation

    CONSTRAINT contact_enquiries_category_check
        CHECK (
            category IN (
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
        ),

    CONSTRAINT contact_enquiries_subject_check
        CHECK (
            subject = btrim(subject)
            AND char_length(subject) BETWEEN 1 AND 150
        ),

    CONSTRAINT contact_enquiries_message_check
        CHECK (
            message = btrim(message)
            AND char_length(message) BETWEEN 1 AND 3000
        ),

    CONSTRAINT contact_enquiries_source_check
        CHECK (
            source IN (
                'website',
                'whatsapp',
                'phone',
                'email',
                'walk_in',
                'other'
            )
        ),


    -- Departmental validation

    CONSTRAINT contact_enquiries_department_check
        CHECK (
            department IS NULL
            OR department IN (
                'academy',
                'professional_services',
                'it_solutions',
                'find_an_expert',
                'finance'
            )
        ),

    CONSTRAINT contact_enquiries_assignment_check
        CHECK (
            (
                assigned_to IS NULL
                AND assigned_by IS NULL
                AND assigned_at IS NULL
            )
            OR
            (
                assigned_to IS NOT NULL
                AND assigned_by IS NOT NULL
                AND assigned_at IS NOT NULL
            )
        ),


    -- Workflow validation

    CONSTRAINT contact_enquiries_status_check
        CHECK (
            status IN (
                'new',
                'assigned',
                'in_progress',
                'awaiting_customer',
                'resolved',
                'closed'
            )
        ),

    CONSTRAINT contact_enquiries_summary_check
        CHECK (
            resolution_summary IS NULL
            OR (
                resolution_summary = btrim(resolution_summary)
                AND char_length(resolution_summary)
                    BETWEEN 1 AND 2000
            )
        ),

    CONSTRAINT contact_enquiries_resolution_check
        CHECK (
            (
                resolved_at IS NULL
                AND resolved_by IS NULL
            )
            OR
            (
                resolved_at IS NOT NULL
                AND resolved_by IS NOT NULL
                AND status IN ('resolved', 'closed')
            )
        ),

    CONSTRAINT contact_enquiries_resolved_status_check
        CHECK (
            status <> 'resolved'
            OR (
                resolved_at IS NOT NULL
                AND resolved_by IS NOT NULL
                AND resolution_summary IS NOT NULL
            )
        ),

    CONSTRAINT contact_enquiries_closure_check
        CHECK (
            (
                status = 'closed'
                AND closed_at IS NOT NULL
                AND closed_by IS NOT NULL
                AND resolution_summary IS NOT NULL
            )
            OR
            (
                status <> 'closed'
                AND closed_at IS NULL
                AND closed_by IS NULL
            )
        ),


    -- Privacy and public submission validation

    CONSTRAINT contact_enquiries_privacy_check
        CHECK (
            (
                privacy_acknowledged_at IS NULL
                AND privacy_notice_version IS NULL
            )
            OR
            (
                privacy_acknowledged_at IS NOT NULL
                AND privacy_notice_version IS NOT NULL
                AND privacy_notice_version =
                    btrim(privacy_notice_version)
                AND char_length(privacy_notice_version)
                    BETWEEN 1 AND 100
            )
        ),

    CONSTRAINT contact_enquiries_website_check
        CHECK (
            source <> 'website'
            OR (
                privacy_acknowledged_at IS NOT NULL
                AND privacy_notice_version IS NOT NULL
                AND submission_id IS NOT NULL
                AND created_by IS NULL
            )
        )
);


-- 4. Immediate security lockdown

ALTER TABLE public.contact_enquiries
    ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.contact_enquiries
FROM PUBLIC, anon, authenticated;


-- 5. Documentation

COMMENT ON TABLE public.contact_enquiries IS
    'Public and staff-recorded contact enquiries.';

COMMENT ON COLUMN public.contact_enquiries.enquiry_reference IS
    'Permanent enquiry reference generated by a database sequence.';

COMMENT ON COLUMN public.contact_enquiries.customer_id IS
    'Optional verified link to an existing customer record.';

COMMENT ON COLUMN public.contact_enquiries.category IS
    'Original enquiry category selected during submission.';

COMMENT ON COLUMN public.contact_enquiries.department IS
    'Current authorised department responsible for the enquiry.';

COMMENT ON COLUMN public.contact_enquiries.submission_id IS
    'Unique submission identifier for public request idempotency.';

COMMENT ON COLUMN public.contact_enquiries.privacy_notice_version IS
    'Version of the privacy notice acknowledged during submission.';

COMMIT;