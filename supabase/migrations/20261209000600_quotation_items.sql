
BEGIN;

CREATE TABLE public.quotation_items (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),

    quotation_id uuid NOT NULL
        REFERENCES public.quotations(id)
        ON DELETE RESTRICT,

    description text NOT NULL
        CHECK (
            char_length(btrim(description))
                BETWEEN 1 AND 2000
        ),

    quantity numeric(12,3) NOT NULL DEFAULT 1
        CHECK (quantity > 0),

    unit_price numeric(14,2) NOT NULL
        CHECK (unit_price >= 0),

    line_total numeric(14,2)
        GENERATED ALWAYS AS (
            round(quantity * unit_price, 2)
        ) STORED,

    display_order integer NOT NULL DEFAULT 0
        CHECK (display_order >= 0),

    created_at timestamptz NOT NULL DEFAULT now(),

    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX quotation_items_quotation_order_idx
    ON public.quotation_items(
        quotation_id,
        display_order
    );

CREATE TRIGGER quotation_items_updated_at
    BEFORE UPDATE ON public.quotation_items
    FOR EACH ROW
    EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.quotation_items
    ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.quotation_items
    FROM PUBLIC, anon, authenticated,
         service_role, bynatek_enquiry_gateway;

COMMENT ON TABLE public.quotation_items IS
    'Itemised quotation charges with database-generated line totals.';

COMMIT;
