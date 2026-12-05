
BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- STEP 21.4.3 - ACADEMY PAYMENTS
-- =====================================================

CREATE TABLE public.academy_payments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    payment_reference TEXT NOT NULL UNIQUE,

    submission_id UUID NOT NULL UNIQUE
        DEFAULT gen_random_uuid(),

    customer_id UUID NOT NULL
        REFERENCES public.customers(id)
        ON DELETE RESTRICT,

    transaction_type TEXT NOT NULL DEFAULT 'payment',

    original_payment_id UUID
        REFERENCES public.academy_payments(id)
        ON DELETE RESTRICT,

    amount NUMERIC(14,2) NOT NULL,

    currency TEXT NOT NULL DEFAULT 'NGN',

    payment_method TEXT NOT NULL,

    transaction_reference TEXT,

    payment_date DATE NOT NULL,

    verification_status TEXT NOT NULL
        DEFAULT 'pending_verification',

    recording_notes TEXT,

    reversal_reason TEXT,

    recorded_by UUID NOT NULL
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    verified_by UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    verified_at TIMESTAMPTZ,

    verification_notes TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    -- Reference integrity

    CONSTRAINT academy_payments_reference_valid
        CHECK (
            char_length(payment_reference)
                BETWEEN 3 AND 60
            AND payment_reference
                ~ '^[A-Z0-9]+(-[A-Z0-9]+)*$'
        ),

    CONSTRAINT academy_payments_amount_valid
        CHECK (
            amount > 0
            AND amount < 'NaN'::NUMERIC
        ),

    CONSTRAINT academy_payments_currency_valid
        CHECK (currency = 'NGN'),

    -- Transaction classification

    CONSTRAINT academy_payments_type_valid
        CHECK (
            transaction_type IN (
                'payment',
                'reversal'
            )
        ),

    CONSTRAINT academy_payments_original_valid
        CHECK (
            (
                transaction_type = 'payment'
                AND original_payment_id IS NULL
                AND reversal_reason IS NULL
            )
            OR (
                transaction_type = 'reversal'
                AND original_payment_id IS NOT NULL
                AND original_payment_id <> id
                AND reversal_reason IS NOT NULL
                AND char_length(btrim(reversal_reason))
                    BETWEEN 1 AND 2000
            )
        ),

    -- Payment methods

    CONSTRAINT academy_payments_method_valid
        CHECK (
            payment_method IN (
                'bank_transfer',
                'cash',
                'pos',
                'other'
            )
        ),

    CONSTRAINT academy_payments_transaction_ref_valid
        CHECK (
            transaction_reference IS NULL
            OR (
                transaction_reference =
                    btrim(transaction_reference)
                AND char_length(transaction_reference)
                    BETWEEN 1 AND 200
            )
        ),

    CONSTRAINT academy_payments_recording_notes_valid
        CHECK (
            recording_notes IS NULL
            OR char_length(btrim(recording_notes))
                BETWEEN 1 AND 2000
        ),

    -- Verification lifecycle

    CONSTRAINT academy_payments_status_valid
        CHECK (
            verification_status IN (
                'pending_verification',
                'verified',
                'rejected'
            )
        ),

    CONSTRAINT academy_payments_verification_valid
        CHECK (
            (
                verification_status =
                    'pending_verification'
                AND verified_by IS NULL
                AND verified_at IS NULL
                AND verification_notes IS NULL
            )
            OR (
                verification_status IN (
                    'verified',
                    'rejected'
                )
                AND verified_by IS NOT NULL
                AND verified_at IS NOT NULL
                AND verification_notes IS NOT NULL
                AND char_length(
                    btrim(verification_notes)
                ) BETWEEN 1 AND 2000
            )
        ),

    CONSTRAINT academy_payments_verification_date_valid
        CHECK (
            verified_at IS NULL
            OR verified_at >= created_at
        ),

    CONSTRAINT academy_payments_reversal_verified
        CHECK (
            transaction_type <> 'reversal'
            OR verification_status = 'verified'
        )
);

-- Payment lookup indexes

CREATE INDEX academy_payments_customer_idx
    ON public.academy_payments(customer_id);

CREATE INDEX academy_payments_original_idx
    ON public.academy_payments(original_payment_id)
    WHERE original_payment_id IS NOT NULL;

CREATE INDEX academy_payments_status_idx
    ON public.academy_payments(
        verification_status,
        created_at DESC
    );

CREATE INDEX academy_payments_date_idx
    ON public.academy_payments(payment_date DESC);

CREATE INDEX academy_payments_transaction_ref_idx
    ON public.academy_payments(
        lower(transaction_reference)
    )
    WHERE transaction_reference IS NOT NULL;

CREATE INDEX academy_payments_recorded_by_idx
    ON public.academy_payments(recorded_by);

CREATE INDEX academy_payments_verified_by_idx
    ON public.academy_payments(verified_by);

CREATE TRIGGER academy_payments_updated_at
    BEFORE UPDATE ON public.academy_payments
    FOR EACH ROW
    EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.academy_payments
    ENABLE ROW LEVEL SECURITY;

REVOKE ALL PRIVILEGES
    ON TABLE public.academy_payments
    FROM PUBLIC, anon, authenticated,
         service_role, bynatek_enquiry_gateway;

COMMENT ON TABLE public.academy_payments IS
    'Academy payment claims, verified receipts and linked accounting reversals.';

COMMENT ON COLUMN public.academy_payments.original_payment_id IS
    'Original payment referenced by a full or partial reversal.';

COMMENT ON COLUMN public.academy_payments.amount IS
    'Positive transaction amount. Transaction type determines its accounting direction.';

COMMENT ON COLUMN public.academy_payments.verification_status IS
    'Verification decision for this transaction, not the derived enrolment payment status.';

COMMIT;
