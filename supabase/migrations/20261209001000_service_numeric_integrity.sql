
BEGIN;

ALTER TABLE public.service_requests
    ADD CONSTRAINT service_requests_budget_finite
    CHECK (
        estimated_budget IS NULL
        OR estimated_budget < 'NaN'::numeric
    );

ALTER TABLE public.quotations
    ADD CONSTRAINT quotations_amounts_finite
    CHECK (
        subtotal < 'NaN'::numeric
        AND discount_amount < 'NaN'::numeric
        AND tax_amount < 'NaN'::numeric
        AND total_amount < 'NaN'::numeric
        AND required_initial_payment < 'NaN'::numeric
    );

ALTER TABLE public.quotation_items
    ADD CONSTRAINT quotation_items_amounts_finite
    CHECK (
        quantity < 'NaN'::numeric
        AND unit_price < 'NaN'::numeric
        AND line_total < 'NaN'::numeric
    );

COMMIT;
