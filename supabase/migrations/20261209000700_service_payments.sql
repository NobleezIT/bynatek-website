
BEGIN;

CREATE TABLE public.service_payments (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),

    payment_reference text NOT NULL UNIQUE,

    submission_id uuid NOT NULL UNIQUE
        DEFAULT gen_random_uuid(),

    customer_id uuid NOT NULL
        REFERENCES public.customers(id)
        ON DELETE RESTRICT,

    department text NOT NULL,

    transaction_type text NOT NULL DEFAULT 'payment',

    original_payment_id uuid,

    amount numeric(14,2) NOT NULL,

    currency text NOT NULL DEFAULT 'NGN',

    payment_method text NOT NULL,

    transaction_reference text,

    payment_date date NOT NULL,

    verification_status text NOT NULL
        DEFAULT 'pending_verification',

    recording_notes text,

    reversal_reason text,

    recorded_by uuid NOT NULL
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    verified_by uuid
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    verified_at timestamptz,

    verification_notes text,

    created_at timestamptz NOT NULL DEFAULT now(),

    updated_at timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT service_payments_reference_valid
        CHECK (
            char_length(payment_reference)
                BETWEEN 3 AND 60
            AND payment_reference
                ~ '^[A-Z0-9]+(-[A-Z0-9]+)*$'
        ),

    CONSTRAINT service_payments_department_valid
        CHECK (
            department IN (
                'professional_services',
                'it_solutions'
            )
        ),

    CONSTRAINT service_payments_identity_unique
        UNIQUE (id, customer_id, department),

    CONSTRAINT service_payments_original_fkey
        FOREIGN KEY (
            original_payment_id,
            customer_id,
            department
        )
        REFERENCES public.service_payments(
            id,
            customer_id,
            department
        )
        ON DELETE RESTRICT
        DEFERRABLE INITIALLY IMMEDIATE,

    CONSTRAINT service_payments_amount_valid
        CHECK (
            amount > 0
            AND amount < 'NaN'::numeric
        ),

    CONSTRAINT service_payments_currency_valid
        CHECK (currency = 'NGN'),

    CONSTRAINT service_payments_type_valid
        CHECK (
            transaction_type IN (
                'payment',
                'reversal'
            )
        ),

    CONSTRAINT service_payments_original_valid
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

    CONSTRAINT service_payments_method_valid
        CHECK (
            payment_method IN (
                'bank_transfer',
                'cash',
                'pos',
                'other'
            )
        ),

    CONSTRAINT service_payments_transaction_ref_valid
        CHECK (
            transaction_reference IS NULL
            OR (
                transaction_reference =
                    btrim(transaction_reference)
                AND char_length(transaction_reference)
                    BETWEEN 1 AND 200
            )
        ),

    CONSTRAINT service_payments_recording_notes_valid
        CHECK (
            recording_notes IS NULL
            OR char_length(btrim(recording_notes))
                BETWEEN 1 AND 2000
        ),

    CONSTRAINT service_payments_status_valid
        CHECK (
            verification_status IN (
                'pending_verification',
                'verified',
                'rejected'
            )
        ),

    CONSTRAINT service_payments_verification_valid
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

    CONSTRAINT service_payments_verification_date_valid
        CHECK (
            verified_at IS NULL
            OR verified_at >= created_at
        ),

    CONSTRAINT service_payments_reversal_verified
        CHECK (
            transaction_type <> 'reversal'
            OR verification_status = 'verified'
        )
);

CREATE INDEX service_payments_customer_idx
    ON public.service_payments(customer_id);

CREATE INDEX service_payments_department_status_idx
    ON public.service_payments(
        department,
        verification_status,
        created_at DESC
    );

CREATE INDEX service_payments_original_idx
    ON public.service_payments(original_payment_id)
    WHERE original_payment_id IS NOT NULL;

CREATE INDEX service_payments_date_idx
    ON public.service_payments(payment_date DESC);

CREATE INDEX service_payments_transaction_ref_idx
    ON public.service_payments(
        lower(transaction_reference)
    )
    WHERE transaction_reference IS NOT NULL;

CREATE INDEX service_payments_recorded_by_idx
    ON public.service_payments(recorded_by);

CREATE INDEX service_payments_verified_by_idx
    ON public.service_payments(verified_by);

CREATE TRIGGER service_payments_updated_at
    BEFORE UPDATE ON public.service_payments
    FOR EACH ROW
    EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.service_payments
    ENABLE ROW LEVEL SECURITY;

REVOKE ALL PRIVILEGES
    ON TABLE public.service_payments
    FROM PUBLIC, anon, authenticated,
         service_role, bynatek_enquiry_gateway;

COMMENT ON TABLE public.service_payments IS
    'Shared service payment claims, verified receipts and linked accounting reversals.';

COMMENT ON COLUMN public.service_payments.amount IS
    'Positive transaction amount; transaction type determines accounting direction.';

COMMENT ON COLUMN public.service_payments.original_payment_id IS
    'Original payment affected by a full or partial reversal.';

COMMENT ON COLUMN public.service_payments.verification_status IS
    'Verification decision for this transaction, not the derived quotation settlement status.';

COMMIT;
