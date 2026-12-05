
BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- STEP 21.4.2 - ACADEMY ENROLMENTS
-- =====================================================

CREATE TABLE public.course_enrollments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    enrollment_reference TEXT NOT NULL UNIQUE,

    registration_id UUID NOT NULL UNIQUE
        REFERENCES public.course_registrations(id)
        ON DELETE RESTRICT,

    cohort_id UUID NOT NULL
        REFERENCES public.course_cohorts(id)
        ON DELETE RESTRICT,

    participant_id UUID NOT NULL
        REFERENCES public.academy_participants(id)
        ON DELETE RESTRICT,

    customer_id UUID NOT NULL
        REFERENCES public.customers(id)
        ON DELETE RESTRICT,

    original_fee NUMERIC(14,2) NOT NULL,

    discount_amount NUMERIC(14,2) NOT NULL DEFAULT 0,

    agreed_fee NUMERIC(14,2) NOT NULL,

    currency TEXT NOT NULL DEFAULT 'NGN',

    instalments_allowed BOOLEAN NOT NULL DEFAULT false,

    required_initial_payment NUMERIC(14,2) NOT NULL,

    payment_deadline TIMESTAMPTZ,

    discount_reason TEXT,

    discount_approved_by UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    discount_approved_at TIMESTAMPTZ,

    status TEXT NOT NULL DEFAULT 'pending_confirmation',

    confirmed_at TIMESTAMPTZ,

    confirmed_by UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    started_at TIMESTAMPTZ,

    started_by UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    completed_at TIMESTAMPTZ,

    completed_by UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    withdrawn_at TIMESTAMPTZ,

    withdrawn_by UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    withdrawal_reason TEXT,

    cancelled_at TIMESTAMPTZ,

    cancelled_by UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    cancellation_reason TEXT,

    created_by UUID NOT NULL
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),


    -- Reference integrity

    CONSTRAINT course_enrollments_reference_valid
        CHECK (
            char_length(enrollment_reference)
                BETWEEN 3 AND 60
            AND enrollment_reference
                ~ '^[A-Z0-9]+(-[A-Z0-9]+)*$'
        ),


    -- Financial agreement

    CONSTRAINT course_enrollments_amounts_valid
        CHECK (
            original_fee >= 0
            AND original_fee < 'NaN'::NUMERIC
            AND discount_amount >= 0
            AND discount_amount < 'NaN'::NUMERIC
            AND agreed_fee >= 0
            AND agreed_fee < 'NaN'::NUMERIC
            AND discount_amount <= original_fee
            AND agreed_fee =
                original_fee - discount_amount
        ),

    CONSTRAINT course_enrollments_currency_valid
        CHECK (currency = 'NGN'),

    CONSTRAINT course_enrollments_initial_payment_valid
        CHECK (
            required_initial_payment >= 0
            AND required_initial_payment < 'NaN'::NUMERIC
            AND required_initial_payment <= agreed_fee
        ),

    CONSTRAINT course_enrollments_full_payment_valid
        CHECK (
            instalments_allowed = true
            OR required_initial_payment = agreed_fee
        ),

    CONSTRAINT course_enrollments_instalment_valid
        CHECK (
            instalments_allowed = false
            OR (
                agreed_fee > 0
                AND required_initial_payment > 0
                AND required_initial_payment < agreed_fee
                AND payment_deadline IS NOT NULL
            )
        ),

    CONSTRAINT course_enrollments_discount_valid
        CHECK (
            (
                discount_amount = 0
                AND discount_reason IS NULL
                AND discount_approved_by IS NULL
                AND discount_approved_at IS NULL
            )
            OR (
                discount_amount > 0
                AND discount_reason IS NOT NULL
                AND char_length(btrim(discount_reason))
                    BETWEEN 1 AND 2000
                AND discount_approved_by IS NOT NULL
                AND discount_approved_at IS NOT NULL
            )
        ),


    -- Enrolment lifecycle

    CONSTRAINT course_enrollments_status_valid
        CHECK (
            status IN (
                'pending_confirmation',
                'confirmed',
                'in_progress',
                'completed',
                'withdrawn',
                'cancelled'
            )
        ),

    CONSTRAINT course_enrollments_confirmation_pair
        CHECK (
            (
                confirmed_at IS NULL
                AND confirmed_by IS NULL
            )
            OR (
                confirmed_at IS NOT NULL
                AND confirmed_by IS NOT NULL
            )
        ),

    CONSTRAINT course_enrollments_confirmation_valid
        CHECK (
            status NOT IN (
                'confirmed',
                'in_progress',
                'completed',
                'withdrawn'
            )
            OR (
                confirmed_at IS NOT NULL
                AND confirmed_by IS NOT NULL
            )
        ),

    CONSTRAINT course_enrollments_pending_valid
        CHECK (
            status <> 'pending_confirmation'
            OR confirmed_at IS NULL
        ),

    CONSTRAINT course_enrollments_start_pair
        CHECK (
            (
                started_at IS NULL
                AND started_by IS NULL
            )
            OR (
                started_at IS NOT NULL
                AND started_by IS NOT NULL
                AND confirmed_at IS NOT NULL
                AND started_at >= confirmed_at
            )
        ),

    CONSTRAINT course_enrollments_start_valid
        CHECK (
            (
                status IN ('in_progress', 'completed')
                AND started_at IS NOT NULL
            )
            OR status IN ('withdrawn', 'cancelled')
            OR (
                status IN (
                    'pending_confirmation',
                    'confirmed'
                )
                AND started_at IS NULL
            )
        ),

    CONSTRAINT course_enrollments_completion_valid
        CHECK (
            (
                status = 'completed'
                AND completed_at IS NOT NULL
                AND completed_by IS NOT NULL
                AND started_at IS NOT NULL
                AND completed_at >= started_at
            )
            OR (
                status <> 'completed'
                AND completed_at IS NULL
                AND completed_by IS NULL
            )
        ),

    CONSTRAINT course_enrollments_withdrawal_valid
        CHECK (
            (
                status = 'withdrawn'
                AND withdrawn_at IS NOT NULL
                AND withdrawn_by IS NOT NULL
                AND withdrawal_reason IS NOT NULL
                AND char_length(btrim(withdrawal_reason))
                    BETWEEN 1 AND 2000
                AND confirmed_at IS NOT NULL
                AND withdrawn_at >= confirmed_at
                AND (
                    started_at IS NULL
                    OR withdrawn_at >= started_at
                )
            )
            OR (
                status <> 'withdrawn'
                AND withdrawn_at IS NULL
                AND withdrawn_by IS NULL
                AND withdrawal_reason IS NULL
            )
        ),

    CONSTRAINT course_enrollments_cancellation_valid
        CHECK (
            (
                status = 'cancelled'
                AND cancelled_at IS NOT NULL
                AND cancelled_by IS NOT NULL
                AND cancellation_reason IS NOT NULL
                AND char_length(btrim(cancellation_reason))
                    BETWEEN 1 AND 2000
                AND cancelled_at >= created_at
                AND (
                    confirmed_at IS NULL
                    OR cancelled_at >= confirmed_at
                )
                AND (
                    started_at IS NULL
                    OR cancelled_at >= started_at
                )
            )
            OR (
                status <> 'cancelled'
                AND cancelled_at IS NULL
                AND cancelled_by IS NULL
                AND cancellation_reason IS NULL
            )
        ),

    CONSTRAINT course_enrollments_confirmation_date_valid
        CHECK (
            confirmed_at IS NULL
            OR confirmed_at >= created_at
        )
);


-- Prevent duplicate current enrolments.
-- Completed enrolments also prevent accidental
-- re-enrolment in the same completed training batch.

CREATE UNIQUE INDEX course_enrollments_participant_cohort_uidx
    ON public.course_enrollments(
        participant_id,
        cohort_id
    )
    WHERE status IN (
        'pending_confirmation',
        'confirmed',
        'in_progress',
        'completed'
    );

CREATE INDEX course_enrollments_cohort_idx
    ON public.course_enrollments(cohort_id);

CREATE INDEX course_enrollments_participant_idx
    ON public.course_enrollments(participant_id);

CREATE INDEX course_enrollments_customer_idx
    ON public.course_enrollments(customer_id);

CREATE INDEX course_enrollments_status_idx
    ON public.course_enrollments(status);

CREATE INDEX course_enrollments_cohort_status_idx
    ON public.course_enrollments(cohort_id, status);

CREATE INDEX course_enrollments_payment_deadline_idx
    ON public.course_enrollments(payment_deadline)
    WHERE payment_deadline IS NOT NULL;

CREATE INDEX course_enrollments_created_by_idx
    ON public.course_enrollments(created_by);

CREATE INDEX course_enrollments_discount_approver_idx
    ON public.course_enrollments(discount_approved_by);

CREATE INDEX course_enrollments_confirmed_by_idx
    ON public.course_enrollments(confirmed_by);

CREATE INDEX course_enrollments_started_by_idx
    ON public.course_enrollments(started_by);

CREATE INDEX course_enrollments_completed_by_idx
    ON public.course_enrollments(completed_by);

CREATE INDEX course_enrollments_withdrawn_by_idx
    ON public.course_enrollments(withdrawn_by);

CREATE INDEX course_enrollments_cancelled_by_idx
    ON public.course_enrollments(cancelled_by);

CREATE TRIGGER course_enrollments_updated_at
    BEFORE UPDATE ON public.course_enrollments
    FOR EACH ROW
    EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.course_enrollments
    ENABLE ROW LEVEL SECURITY;

REVOKE ALL PRIVILEGES
    ON TABLE public.course_enrollments
    FROM PUBLIC, anon, authenticated,
         service_role, bynatek_enquiry_gateway;

COMMENT ON TABLE public.course_enrollments IS
    'Approved Academy learner enrolments with captured financial agreements and training lifecycle history.';

COMMENT ON COLUMN public.course_enrollments.original_fee IS
    'Original applicable fee captured at enrolment creation.';

COMMENT ON COLUMN public.course_enrollments.agreed_fee IS
    'Original fee less authorised discount.';

COMMENT ON COLUMN public.course_enrollments.required_initial_payment IS
    'Captured minimum verified payment required before confirmation.';

COMMIT;
