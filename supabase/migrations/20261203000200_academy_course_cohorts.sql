
BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- STEP 21.4.1 - ACADEMY COURSE COHORTS
-- =====================================================


-- =====================================================
-- 1. COURSE COHORTS
-- =====================================================

CREATE TABLE public.course_cohorts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    course_id UUID NOT NULL
        REFERENCES public.courses(id)
        ON DELETE RESTRICT,

    cohort_reference TEXT NOT NULL UNIQUE,

    name TEXT NOT NULL,

    delivery_mode TEXT NOT NULL,

    audience_type TEXT NOT NULL DEFAULT 'public',

    start_date DATE,

    end_date DATE,

    registration_opens_at TIMESTAMPTZ,

    registration_closes_at TIMESTAMPTZ,

    schedule TEXT,

    venue TEXT,

    capacity INTEGER NOT NULL,

    fee NUMERIC(14,2) NOT NULL,

    currency TEXT NOT NULL DEFAULT 'NGN',

    instalments_allowed BOOLEAN NOT NULL DEFAULT false,

    minimum_initial_payment NUMERIC(14,2) NOT NULL,

    payment_deadline TIMESTAMPTZ,

    status TEXT NOT NULL DEFAULT 'draft',

    cancellation_reason TEXT,

    cancelled_at TIMESTAMPTZ,

    cancelled_by UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    created_by UUID NOT NULL
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),


    -- Basic cohort information

    CONSTRAINT course_cohorts_reference_valid
        CHECK (
            char_length(cohort_reference)
                BETWEEN 3 AND 60
            AND cohort_reference ~ '^[A-Z0-9]+(-[A-Z0-9]+)*$'
        ),

    CONSTRAINT course_cohorts_name_valid
        CHECK (
            char_length(trim(name))
                BETWEEN 3 AND 200
            AND name = trim(name)
        ),

    CONSTRAINT course_cohorts_delivery_valid
        CHECK (
            delivery_mode IN (
                'online',
                'physical',
                'hybrid'
            )
        ),

    CONSTRAINT course_cohorts_audience_valid
        CHECK (
            audience_type IN (
                'public',
                'private'
            )
        ),

    CONSTRAINT course_cohorts_schedule_valid
        CHECK (
            schedule IS NULL
            OR char_length(schedule) <= 5000
        ),

    CONSTRAINT course_cohorts_venue_valid
        CHECK (
            venue IS NULL
            OR char_length(venue) <= 1000
        ),


    -- Scheduling integrity

    CONSTRAINT course_cohorts_date_range_valid
        CHECK (
            start_date IS NULL
            OR end_date IS NULL
            OR end_date >= start_date
        ),

    CONSTRAINT course_cohorts_registration_range_valid
        CHECK (
            registration_opens_at IS NULL
            OR registration_closes_at IS NULL
            OR registration_closes_at
                > registration_opens_at
        ),

    CONSTRAINT course_cohorts_scheduled_dates_valid
        CHECK (
            status IN ('draft', 'cancelled')
            OR (
                start_date IS NOT NULL
                AND end_date IS NOT NULL
            )
        ),

    CONSTRAINT course_cohorts_open_registration_valid
        CHECK (
            status <> 'registration_open'
            OR (
                registration_opens_at IS NOT NULL
                AND registration_closes_at IS NOT NULL
            )
        ),


    -- Capacity and pricing

    CONSTRAINT course_cohorts_capacity_valid
        CHECK (capacity > 0),

    CONSTRAINT course_cohorts_fee_valid
        CHECK (
            fee >= 0
            AND fee < 'NaN'::NUMERIC
        ),

    CONSTRAINT course_cohorts_currency_valid
        CHECK (currency = 'NGN'),

    CONSTRAINT course_cohorts_initial_payment_valid
        CHECK (
            minimum_initial_payment >= 0
            AND minimum_initial_payment < 'NaN'::NUMERIC
            AND minimum_initial_payment <= fee
        ),

    CONSTRAINT course_cohorts_full_payment_valid
        CHECK (
            instalments_allowed = true
            OR minimum_initial_payment = fee
        ),

    CONSTRAINT course_cohorts_free_payment_valid
        CHECK (
            fee > 0
            OR (
                minimum_initial_payment = 0
                AND instalments_allowed = false
            )
        ),

    CONSTRAINT course_cohorts_instalment_valid
        CHECK (
            instalments_allowed = false
            OR (
                fee > 0
                AND minimum_initial_payment > 0
                AND minimum_initial_payment < fee
                AND payment_deadline IS NOT NULL
            )
        ),


    -- Lifecycle integrity

    CONSTRAINT course_cohorts_status_valid
        CHECK (
            status IN (
                'draft',
                'scheduled',
                'registration_open',
                'registration_closed',
                'in_progress',
                'completed',
                'cancelled'
            )
        ),

    CONSTRAINT course_cohorts_cancellation_valid
        CHECK (
            (
                status = 'cancelled'
                AND cancelled_at IS NOT NULL
                AND cancelled_by IS NOT NULL
                AND cancellation_reason IS NOT NULL
                AND char_length(trim(cancellation_reason))
                    BETWEEN 1 AND 2000
            )
            OR (
                status <> 'cancelled'
                AND cancelled_at IS NULL
                AND cancelled_by IS NULL
                AND cancellation_reason IS NULL
            )
        )
);


-- =====================================================
-- 2. COHORT INDEXES
-- =====================================================

CREATE INDEX course_cohorts_course_id_idx
    ON public.course_cohorts(course_id);

CREATE INDEX course_cohorts_course_status_idx
    ON public.course_cohorts(course_id, status);

CREATE INDEX course_cohorts_start_date_idx
    ON public.course_cohorts(start_date);

CREATE INDEX course_cohorts_created_by_idx
    ON public.course_cohorts(created_by);

CREATE INDEX course_cohorts_cancelled_by_idx
    ON public.course_cohorts(cancelled_by);

CREATE INDEX course_cohorts_public_availability_idx
    ON public.course_cohorts(
        course_id,
        registration_opens_at,
        registration_closes_at
    )
    WHERE audience_type = 'public'
        AND status = 'registration_open';


-- =====================================================
-- 3. AUTOMATIC TIMESTAMPS
-- =====================================================

CREATE TRIGGER course_cohorts_updated_at
    BEFORE UPDATE ON public.course_cohorts
    FOR EACH ROW
    EXECUTE FUNCTION public.set_updated_at();


-- =====================================================
-- 4. SECURITY FOUNDATION
-- =====================================================

ALTER TABLE public.course_cohorts
    ENABLE ROW LEVEL SECURITY;

REVOKE ALL PRIVILEGES
    ON TABLE public.course_cohorts
    FROM PUBLIC, anon, authenticated,
         service_role, bynatek_enquiry_gateway;


-- =====================================================
-- 5. DATABASE DOCUMENTATION
-- =====================================================

COMMENT ON TABLE public.course_cohorts IS
    'Individual Academy training batches with independent schedules, capacity and pricing.';

COMMENT ON COLUMN public.course_cohorts.capacity IS
    'Maximum permitted occupied seats. Transactional enforcement is implemented with enrolment operations.';

COMMENT ON COLUMN public.course_cohorts.minimum_initial_payment IS
    'Minimum verified payment required before enrolment confirmation.';

COMMENT ON COLUMN public.course_cohorts.payment_deadline IS
    'Configured deadline for outstanding payments. Overdue cases are managed manually.';

COMMENT ON COLUMN public.course_cohorts.audience_type IS
    'Public cohorts may be advertised. Private cohorts support staff-managed training.';

COMMIT;
