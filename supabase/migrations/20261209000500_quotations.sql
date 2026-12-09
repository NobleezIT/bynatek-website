
BEGIN;

CREATE TABLE public.quotations (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),

    quotation_reference text NOT NULL UNIQUE
        CHECK (
            char_length(quotation_reference)
                BETWEEN 3 AND 60
            AND quotation_reference ~
                '^[A-Z0-9]+(-[A-Z0-9]+)*$'
        ),

    submission_id uuid NOT NULL UNIQUE
        DEFAULT gen_random_uuid(),

    service_request_id uuid NOT NULL
        REFERENCES public.service_requests(id)
        ON DELETE RESTRICT,

    revision_number integer NOT NULL DEFAULT 1
        CHECK (revision_number >= 1),

    previous_quotation_id uuid,

    scope_of_work text NOT NULL
        CHECK (
            char_length(btrim(scope_of_work))
                BETWEEN 1 AND 10000
        ),

    delivery_timeframe text NOT NULL
        CHECK (
            char_length(btrim(delivery_timeframe))
                BETWEEN 1 AND 500
        ),

    terms text NOT NULL
        CHECK (
            char_length(btrim(terms))
                BETWEEN 1 AND 10000
        ),

    currency text NOT NULL DEFAULT 'NGN'
        CHECK (currency = 'NGN'),

    subtotal numeric(14,2) NOT NULL DEFAULT 0
        CHECK (subtotal >= 0),

    discount_amount numeric(14,2) NOT NULL DEFAULT 0
        CHECK (discount_amount >= 0),

    tax_amount numeric(14,2) NOT NULL DEFAULT 0
        CHECK (tax_amount >= 0),

    total_amount numeric(14,2)
        GENERATED ALWAYS AS (
            subtotal - discount_amount + tax_amount
        ) STORED,

    required_initial_payment numeric(14,2)
        NOT NULL DEFAULT 0
        CHECK (required_initial_payment >= 0),

    payment_terms text NOT NULL
        CHECK (
            char_length(btrim(payment_terms))
                BETWEEN 1 AND 5000
        ),

    status text NOT NULL DEFAULT 'draft'
        CHECK (
            status IN (
                'draft',
                'issued',
                'accepted',
                'declined',
                'expired',
                'superseded',
                'withdrawn'
            )
        ),

    valid_until timestamptz NOT NULL,

    issued_by uuid
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    issued_at timestamptz,

    accepted_by uuid
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    accepted_at timestamptz,

    acceptance_method text
        CHECK (
            acceptance_method IS NULL
            OR acceptance_method IN (
                'email',
                'whatsapp',
                'signed_document',
                'phone',
                'in_person',
                'other'
            )
        ),

    acceptance_evidence text
        CHECK (
            acceptance_evidence IS NULL
            OR char_length(btrim(acceptance_evidence))
                BETWEEN 1 AND 5000
        ),

    status_reason text
        CHECK (
            status_reason IS NULL
            OR char_length(btrim(status_reason))
                BETWEEN 1 AND 2000
        ),

    created_by uuid NOT NULL
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    created_at timestamptz NOT NULL DEFAULT now(),

    updated_at timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT quotations_request_revision_unique
        UNIQUE (service_request_id, revision_number),

    CONSTRAINT quotations_id_request_unique
        UNIQUE (id, service_request_id),

    CONSTRAINT quotations_previous_revision_fkey
        FOREIGN KEY (
            previous_quotation_id,
            service_request_id
        )
        REFERENCES public.quotations(
            id,
            service_request_id
        )
        ON DELETE RESTRICT,

    CONSTRAINT quotations_revision_relationship_check
        CHECK (
            (
                revision_number = 1
                AND previous_quotation_id IS NULL
            )
            OR (
                revision_number > 1
                AND previous_quotation_id IS NOT NULL
                AND previous_quotation_id <> id
            )
        ),

    CONSTRAINT quotations_discount_limit_check
        CHECK (discount_amount <= subtotal),

    CONSTRAINT quotations_initial_payment_limit_check
        CHECK (
            required_initial_payment <= total_amount
        ),

    CONSTRAINT quotations_issuance_metadata_check
        CHECK (
            (issued_by IS NULL) = (issued_at IS NULL)
            AND (
                status NOT IN (
                    'issued',
                    'accepted',
                    'declined',
                    'expired',
                    'superseded'
                )
                OR issued_at IS NOT NULL
            )
            AND (
                status <> 'draft'
                OR issued_at IS NULL
            )
        ),

    CONSTRAINT quotations_validity_period_check
        CHECK (
            issued_at IS NULL
            OR valid_until > issued_at
        ),

    CONSTRAINT quotations_acceptance_metadata_check
        CHECK (
            (
                status = 'accepted'
                AND accepted_by IS NOT NULL
                AND accepted_at IS NOT NULL
                AND acceptance_method IS NOT NULL
                AND acceptance_evidence IS NOT NULL
            )
            OR (
                status <> 'accepted'
                AND accepted_by IS NULL
                AND accepted_at IS NULL
                AND acceptance_method IS NULL
                AND acceptance_evidence IS NULL
            )
        ),

    CONSTRAINT quotations_acceptance_period_check
        CHECK (
            accepted_at IS NULL
            OR (
                issued_at IS NOT NULL
                AND accepted_at >= issued_at
                AND accepted_at <= valid_until
            )
        ),

    CONSTRAINT quotations_transition_reason_required
        CHECK (
            status NOT IN (
                'declined',
                'superseded',
                'withdrawn'
            )
            OR status_reason IS NOT NULL
        )
);

CREATE UNIQUE INDEX quotations_one_accepted_per_request
    ON public.quotations(service_request_id)
    WHERE status = 'accepted';

CREATE UNIQUE INDEX quotations_one_issued_per_request
    ON public.quotations(service_request_id)
    WHERE status = 'issued';

CREATE INDEX quotations_request_status_idx
    ON public.quotations(
        service_request_id,
        status
    );

CREATE INDEX quotations_status_validity_idx
    ON public.quotations(status, valid_until);

CREATE INDEX quotations_previous_revision_idx
    ON public.quotations(previous_quotation_id);

CREATE INDEX quotations_created_by_idx
    ON public.quotations(created_by);

CREATE TRIGGER quotations_updated_at
    BEFORE UPDATE ON public.quotations
    FOR EACH ROW
    EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.quotations
    ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.quotations
    FROM PUBLIC, anon, authenticated,
         service_role, bynatek_enquiry_gateway;

COMMENT ON TABLE public.quotations IS
    'Versioned commercial quotations for Professional Services and IT Solutions.';

COMMENT ON COLUMN public.quotations.subtotal IS
    'Item subtotal maintained by controlled quotation operations.';

COMMENT ON COLUMN public.quotations.acceptance_evidence IS
    'Staff-recorded evidence of customer acceptance; not a public acceptance mechanism.';

COMMIT;
