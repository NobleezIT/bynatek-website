
BEGIN;

CREATE TABLE public.service_payment_allocations (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),

    submission_id uuid NOT NULL UNIQUE
        DEFAULT gen_random_uuid(),

    payment_id uuid NOT NULL
        REFERENCES public.service_payments(id)
        ON DELETE RESTRICT,

    quotation_id uuid NOT NULL
        REFERENCES public.quotations(id)
        ON DELETE RESTRICT,

    allocation_type text NOT NULL
        DEFAULT 'allocation',

    original_allocation_id uuid,

    allocated_amount numeric(14,2) NOT NULL,

    allocation_notes text,

    allocated_by uuid NOT NULL
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    created_at timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT service_allocations_identity_unique
        UNIQUE (id, quotation_id),

    CONSTRAINT service_allocations_original_fkey
        FOREIGN KEY (
            original_allocation_id,
            quotation_id
        )
        REFERENCES public.service_payment_allocations(
            id,
            quotation_id
        )
        ON DELETE RESTRICT,

    CONSTRAINT service_allocations_amount_valid
        CHECK (
            allocated_amount > 0
            AND allocated_amount < 'NaN'::numeric
        ),

    CONSTRAINT service_allocations_type_valid
        CHECK (
            allocation_type IN (
                'allocation',
                'reversal'
            )
        ),

    CONSTRAINT service_allocations_original_valid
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

    CONSTRAINT service_allocations_notes_valid
        CHECK (
            allocation_notes IS NULL
            OR char_length(btrim(allocation_notes))
                BETWEEN 1 AND 2000
        )
);

CREATE UNIQUE INDEX service_allocations_payment_quote_uidx
    ON public.service_payment_allocations(
        payment_id,
        quotation_id
    )
    WHERE allocation_type = 'allocation';

CREATE UNIQUE INDEX service_allocations_reversal_uidx
    ON public.service_payment_allocations(
        payment_id,
        original_allocation_id
    )
    WHERE allocation_type = 'reversal';

CREATE INDEX service_allocations_payment_idx
    ON public.service_payment_allocations(payment_id);

CREATE INDEX service_allocations_quotation_idx
    ON public.service_payment_allocations(quotation_id);

CREATE INDEX service_allocations_original_idx
    ON public.service_payment_allocations(
        original_allocation_id
    )
    WHERE original_allocation_id IS NOT NULL;

CREATE INDEX service_allocations_staff_idx
    ON public.service_payment_allocations(allocated_by);

ALTER TABLE public.service_payment_allocations
    ENABLE ROW LEVEL SECURITY;

REVOKE ALL PRIVILEGES
    ON TABLE public.service_payment_allocations
    FROM PUBLIC, anon, authenticated,
         service_role, bynatek_enquiry_gateway;

COMMENT ON TABLE public.service_payment_allocations IS
    'Append-oriented financial allocation records linking service payments to quotations.';

COMMENT ON COLUMN public.service_payment_allocations.original_allocation_id IS
    'Original allocation affected by a linked reversal.';

COMMENT ON COLUMN public.service_payment_allocations.allocated_amount IS
    'Positive allocation amount; allocation type determines accounting direction.';

COMMIT;
