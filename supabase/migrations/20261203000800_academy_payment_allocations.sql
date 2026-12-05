
BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- STEP 21.4.3 - ACADEMY PAYMENT ALLOCATIONS
-- =====================================================

CREATE TABLE public.academy_payment_allocations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    payment_id UUID NOT NULL
        REFERENCES public.academy_payments(id)
        ON DELETE RESTRICT,

    enrollment_id UUID NOT NULL
        REFERENCES public.course_enrollments(id)
        ON DELETE RESTRICT,

    allocation_type TEXT NOT NULL
        DEFAULT 'allocation',

    original_allocation_id UUID
        REFERENCES public.academy_payment_allocations(id)
        ON DELETE RESTRICT,

    allocated_amount NUMERIC(14,2) NOT NULL,

    allocation_notes TEXT,

    allocated_by UUID NOT NULL
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT academy_allocations_amount_valid
        CHECK (
            allocated_amount > 0
            AND allocated_amount < 'NaN'::NUMERIC
        ),

    CONSTRAINT academy_allocations_type_valid
        CHECK (
            allocation_type IN (
                'allocation',
                'reversal'
            )
        ),

    CONSTRAINT academy_allocations_original_valid
        CHECK (
            (
                allocation_type = 'allocation'
                AND original_allocation_id IS NULL
            )
            OR (
                allocation_type = 'reversal'
                AND original_allocation_id IS NOT NULL
                AND original_allocation_id <> id
                AND allocation_notes IS NOT NULL
                AND char_length(btrim(allocation_notes))
                    BETWEEN 1 AND 2000
            )
        ),

    CONSTRAINT academy_allocations_notes_valid
        CHECK (
            allocation_notes IS NULL
            OR char_length(btrim(allocation_notes))
                BETWEEN 1 AND 2000
        )
);

-- One ordinary allocation per payment and enrolment.
-- Subsequent corrections use linked reversal records.

CREATE UNIQUE INDEX academy_allocations_payment_enrollment_uidx
    ON public.academy_payment_allocations(
        payment_id,
        enrollment_id
    )
    WHERE allocation_type = 'allocation';

CREATE UNIQUE INDEX academy_allocations_reversal_uidx
    ON public.academy_payment_allocations(
        payment_id,
        original_allocation_id
    )
    WHERE allocation_type = 'reversal';

CREATE INDEX academy_allocations_payment_idx
    ON public.academy_payment_allocations(payment_id);

CREATE INDEX academy_allocations_enrollment_idx
    ON public.academy_payment_allocations(enrollment_id);

CREATE INDEX academy_allocations_original_idx
    ON public.academy_payment_allocations(
        original_allocation_id
    )
    WHERE original_allocation_id IS NOT NULL;

CREATE INDEX academy_allocations_staff_idx
    ON public.academy_payment_allocations(allocated_by);

ALTER TABLE public.academy_payment_allocations
    ENABLE ROW LEVEL SECURITY;

REVOKE ALL PRIVILEGES
    ON TABLE public.academy_payment_allocations
    FROM PUBLIC, anon, authenticated,
         service_role, bynatek_enquiry_gateway;

COMMENT ON TABLE public.academy_payment_allocations IS
    'Append-oriented allocation records linking Academy payments to individual enrolments.';

COMMENT ON COLUMN public.academy_payment_allocations.original_allocation_id IS
    'Original allocation affected by a linked reversal.';

COMMENT ON COLUMN public.academy_payment_allocations.allocated_amount IS
    'Positive allocation amount. Allocation type determines its accounting direction.';

COMMIT;
