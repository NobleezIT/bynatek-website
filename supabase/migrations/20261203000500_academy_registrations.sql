
BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- STEP 21.4.2 - ACADEMY REGISTRATIONS
-- =====================================================

CREATE TABLE public.course_registrations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    registration_reference TEXT NOT NULL UNIQUE,

    submission_id UUID NOT NULL UNIQUE
        DEFAULT gen_random_uuid(),

    group_registration_id UUID,

    cohort_id UUID NOT NULL
        REFERENCES public.course_cohorts(id)
        ON DELETE RESTRICT,

    customer_id UUID
        REFERENCES public.customers(id)
        ON DELETE RESTRICT,

    customer_registration_request_id UUID
        REFERENCES public.customer_registration_requests(id)
        ON DELETE RESTRICT,

    participant_id UUID
        REFERENCES public.academy_participants(id)
        ON DELETE RESTRICT,

    registration_type TEXT NOT NULL,

    submitted_full_name TEXT NOT NULL,

    submitted_organisation_name TEXT,

    submitted_email TEXT,

    submitted_phone TEXT,

    submitted_participant_name TEXT,

    submitted_age_group TEXT NOT NULL,

    submitted_guardian_relationship TEXT,

    privacy_notice_version TEXT NOT NULL,

    privacy_acknowledged_at TIMESTAMPTZ NOT NULL,

    guardian_consent_version TEXT,

    guardian_consent_at TIMESTAMPTZ,

    consent_given_by_name TEXT,

    source TEXT NOT NULL,

    status TEXT NOT NULL DEFAULT 'pending',

    created_by UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    reviewed_by UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    reviewed_at TIMESTAMPTZ,

    review_notes TEXT,

    cancelled_by UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    cancelled_at TIMESTAMPTZ,

    cancellation_reason TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),


    -- Registration identifiers

    CONSTRAINT course_registrations_reference_valid
        CHECK (
            char_length(registration_reference)
                BETWEEN 3 AND 60
            AND registration_reference
                ~ '^[A-Z0-9]+(-[A-Z0-9]+)*$'
        ),

    CONSTRAINT course_registrations_type_valid
        CHECK (
            registration_type IN (
                'individual',
                'guardian_assisted',
                'corporate'
            )
        ),


    -- Submitted identity information

    CONSTRAINT course_registrations_name_valid
        CHECK (
            submitted_full_name = btrim(submitted_full_name)
            AND char_length(submitted_full_name)
                BETWEEN 1 AND 150
        ),

    CONSTRAINT course_registrations_organisation_valid
        CHECK (
            (
                registration_type = 'corporate'
                AND submitted_organisation_name IS NOT NULL
                AND char_length(
                    btrim(submitted_organisation_name)
                ) BETWEEN 1 AND 200
            )
            OR (
                registration_type <> 'corporate'
                AND submitted_organisation_name IS NULL
            )
        ),

    CONSTRAINT course_registrations_contact_valid
        CHECK (
            submitted_email IS NOT NULL
            OR submitted_phone IS NOT NULL
        ),

    CONSTRAINT course_registrations_email_valid
        CHECK (
            submitted_email IS NULL
            OR (
                char_length(submitted_email) <= 254
                AND submitted_email =
                    lower(btrim(submitted_email))
                AND submitted_email
                    ~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'
            )
        ),

    CONSTRAINT course_registrations_phone_valid
        CHECK (
            submitted_phone IS NULL
            OR submitted_phone ~ '^\+[1-9][0-9]{7,14}$'
        ),

    CONSTRAINT course_registrations_participant_name_valid
        CHECK (
            submitted_participant_name IS NULL
            OR (
                submitted_participant_name =
                    btrim(submitted_participant_name)
                AND char_length(submitted_participant_name)
                    BETWEEN 1 AND 150
            )
        ),

    CONSTRAINT course_registrations_participant_required
        CHECK (
            registration_type = 'individual'
            OR submitted_participant_name IS NOT NULL
        ),

    CONSTRAINT course_registrations_age_group_valid
        CHECK (
            (
                registration_type = 'guardian_assisted'
                AND submitted_age_group IN (
                    'under_13',
                    '13_to_17'
                )
            )
            OR (
                registration_type <> 'guardian_assisted'
                AND submitted_age_group = 'adult'
            )
        ),


    -- Privacy and guardian consent

    CONSTRAINT course_registrations_privacy_valid
        CHECK (
            char_length(btrim(privacy_notice_version))
                BETWEEN 1 AND 100
        ),

    CONSTRAINT course_registrations_guardian_consent_valid
        CHECK (
            (
                registration_type = 'guardian_assisted'
                AND submitted_guardian_relationship IS NOT NULL
                AND char_length(
                    btrim(submitted_guardian_relationship)
                ) BETWEEN 1 AND 100
                AND guardian_consent_version IS NOT NULL
                AND char_length(
                    btrim(guardian_consent_version)
                ) BETWEEN 1 AND 100
                AND guardian_consent_at IS NOT NULL
                AND consent_given_by_name IS NOT NULL
                AND char_length(
                    btrim(consent_given_by_name)
                ) BETWEEN 1 AND 150
            )
            OR (
                registration_type <> 'guardian_assisted'
                AND submitted_guardian_relationship IS NULL
                AND guardian_consent_version IS NULL
                AND guardian_consent_at IS NULL
                AND consent_given_by_name IS NULL
            )
        ),


    -- Registration source and staff attribution

    CONSTRAINT course_registrations_source_valid
        CHECK (
            source IN (
                'public_form',
                'manual',
                'walk_in',
                'phone',
                'whatsapp',
                'email',
                'referral',
                'other'
            )
        ),

    CONSTRAINT course_registrations_creator_valid
        CHECK (
            (
                source = 'public_form'
                AND created_by IS NULL
            )
            OR (
                source <> 'public_form'
                AND created_by IS NOT NULL
            )
        ),

    CONSTRAINT course_registrations_corporate_source_valid
        CHECK (
            registration_type <> 'corporate'
            OR source <> 'public_form'
        ),


    -- Review lifecycle

    CONSTRAINT course_registrations_status_valid
        CHECK (
            status IN (
                'pending',
                'under_review',
                'approved',
                'rejected',
                'cancelled'
            )
        ),

    CONSTRAINT course_registrations_review_pair_valid
        CHECK (
            (
                reviewed_by IS NULL
                AND reviewed_at IS NULL
            )
            OR (
                reviewed_by IS NOT NULL
                AND reviewed_at IS NOT NULL
            )
        ),

    CONSTRAINT course_registrations_pending_valid
        CHECK (
            status <> 'pending'
            OR (
                reviewed_by IS NULL
                AND reviewed_at IS NULL
                AND review_notes IS NULL
            )
        ),

    CONSTRAINT course_registrations_review_notes_valid
        CHECK (
            review_notes IS NULL
            OR char_length(btrim(review_notes))
                BETWEEN 1 AND 2000
        ),

    CONSTRAINT course_registrations_decision_valid
        CHECK (
            status NOT IN ('approved', 'rejected')
            OR (
                reviewed_by IS NOT NULL
                AND reviewed_at IS NOT NULL
                AND review_notes IS NOT NULL
            )
        ),

    CONSTRAINT course_registrations_approval_valid
        CHECK (
            status <> 'approved'
            OR (
                customer_id IS NOT NULL
                AND participant_id IS NOT NULL
            )
        ),

    CONSTRAINT course_registrations_review_date_valid
        CHECK (
            reviewed_at IS NULL
            OR reviewed_at >= created_at
        ),

    CONSTRAINT course_registrations_cancellation_valid
        CHECK (
            (
                status = 'cancelled'
                AND cancelled_by IS NOT NULL
                AND cancelled_at IS NOT NULL
                AND cancellation_reason IS NOT NULL
                AND char_length(
                    btrim(cancellation_reason)
                ) BETWEEN 1 AND 2000
            )
            OR (
                status <> 'cancelled'
                AND cancelled_by IS NULL
                AND cancelled_at IS NULL
                AND cancellation_reason IS NULL
            )
        )
);


-- Registration indexes

CREATE INDEX course_registrations_cohort_idx
    ON public.course_registrations(cohort_id);

CREATE INDEX course_registrations_customer_idx
    ON public.course_registrations(customer_id);

CREATE INDEX course_registrations_customer_request_idx
    ON public.course_registrations(
        customer_registration_request_id
    );

CREATE INDEX course_registrations_participant_idx
    ON public.course_registrations(participant_id);

CREATE INDEX course_registrations_status_idx
    ON public.course_registrations(status, created_at DESC);

CREATE INDEX course_registrations_cohort_status_idx
    ON public.course_registrations(cohort_id, status);

CREATE INDEX course_registrations_group_idx
    ON public.course_registrations(group_registration_id)
    WHERE group_registration_id IS NOT NULL;

CREATE INDEX course_registrations_created_by_idx
    ON public.course_registrations(created_by);

CREATE INDEX course_registrations_reviewed_by_idx
    ON public.course_registrations(reviewed_by);

CREATE INDEX course_registrations_cancelled_by_idx
    ON public.course_registrations(cancelled_by);

CREATE TRIGGER course_registrations_updated_at
    BEFORE UPDATE ON public.course_registrations
    FOR EACH ROW
    EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.course_registrations
    ENABLE ROW LEVEL SECURITY;

REVOKE ALL PRIVILEGES
    ON TABLE public.course_registrations
    FROM PUBLIC, anon, authenticated,
         service_role, bynatek_enquiry_gateway;

COMMENT ON TABLE public.course_registrations IS
    'Academy applications awaiting or retaining administrative review decisions.';

COMMENT ON COLUMN public.course_registrations.submission_id IS
    'Unique submission identifier supporting idempotent registration operations.';

COMMENT ON COLUMN public.course_registrations.group_registration_id IS
    'Shared identifier for related participant applications in a group registration.';

COMMENT ON COLUMN public.course_registrations.customer_registration_request_id IS
    'Optional link to the existing Step 20 customer approval workflow.';

COMMIT;
