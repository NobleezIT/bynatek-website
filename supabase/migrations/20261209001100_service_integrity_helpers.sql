
BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- SERVICE INTEGRITY AND FINANCIAL HELPERS
-- =====================================================

-- 1. Shared transaction locking.
-- Acquire the existing customer lock first.

CREATE FUNCTION private.lock_service_integrity()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN

    IF pg_catalog.current_setting(
        'transaction_isolation'
    ) <> 'read committed'
    THEN
        RAISE EXCEPTION
            'Service operations require READ COMMITTED isolation.'
            USING ERRCODE = '25000';
    END IF;

    PERFORM pg_catalog.pg_advisory_xact_lock(
        20261130,
        20
    );

    PERFORM pg_catalog.pg_advisory_xact_lock(
        20261209,
        22
    );

END;
$function$;


-- 2. Canonical customer eligibility.
-- Used before creating new commercial obligations.

CREATE FUNCTION private.service_customer_is_eligible(
    p_customer_id uuid,
    p_department text
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$

    SELECT EXISTS (
        SELECT 1
        FROM public.customers c
        JOIN public.customer_departments d
            ON d.customer_id = c.id
        WHERE c.id = p_customer_id
        AND c.status IN ('prospect', 'active')
        AND c.merged_into_customer_id IS NULL
        AND d.department = p_department
        AND d.is_active = true
        AND p_department IN (
            'professional_services',
            'it_solutions'
        )
    );

$function$;


-- 3. Calculate quotation subtotal from actual items.

CREATE FUNCTION private.service_quotation_item_subtotal(
    p_quotation_id uuid
)
RETURNS numeric
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$

    SELECT COALESCE(
        SUM(i.line_total),
        0::numeric
    )
    FROM public.quotation_items i
    WHERE i.quotation_id = p_quotation_id;

$function$;


-- 4. Calculate the total verified reversal amount
-- against an original payment.

CREATE FUNCTION private.service_payment_reversed_amount(
    p_payment_id uuid
)
RETURNS numeric
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$

    SELECT COALESCE(
        SUM(p.amount),
        0::numeric
    )
    FROM public.service_payments p
    WHERE p.original_payment_id = p_payment_id
    AND p.transaction_type = 'reversal'
    AND p.verification_status = 'verified';

$function$;


-- 5. Calculate the remaining net amount of an
-- original allocation.

CREATE FUNCTION private.service_allocation_net_amount(
    p_allocation_id uuid
)
RETURNS numeric
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$

    SELECT
        a.allocated_amount
        -
        COALESCE(
            (
                SELECT SUM(r.allocated_amount)
                FROM public.service_payment_allocations r
                JOIN public.service_payments rp
                    ON rp.id = r.payment_id
                WHERE r.original_allocation_id = a.id
                AND r.allocation_type = 'reversal'
                AND rp.transaction_type = 'reversal'
                AND rp.verification_status = 'verified'
                AND rp.original_payment_id = a.payment_id
            ),
            0::numeric
        )
    FROM public.service_payment_allocations a
    JOIN public.service_payments p
        ON p.id = a.payment_id
    WHERE a.id = p_allocation_id
    AND a.allocation_type = 'allocation'
    AND p.transaction_type = 'payment'
    AND p.verification_status = 'verified';

$function$;


-- 6. Calculate net allocated funds from an
-- original verified payment.

CREATE FUNCTION private.service_payment_net_allocated(
    p_payment_id uuid
)
RETURNS numeric
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$

    SELECT COALESCE(
        SUM(
            private.service_allocation_net_amount(a.id)
        ),
        0::numeric
    )
    FROM public.service_payment_allocations a
    WHERE a.payment_id = p_payment_id
    AND a.allocation_type = 'allocation';

$function$;


-- 7. Calculate available verified payment funds.

CREATE FUNCTION private.service_payment_available_amount(
    p_payment_id uuid
)
RETURNS numeric
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$

    SELECT
        p.amount
        -
        private.service_payment_reversed_amount(p.id)
        -
        private.service_payment_net_allocated(p.id)
    FROM public.service_payments p
    WHERE p.id = p_payment_id
    AND p.transaction_type = 'payment'
    AND p.verification_status = 'verified';

$function$;


-- 8. Calculate net verified funds allocated
-- to a quotation.

CREATE FUNCTION private.service_quotation_net_paid(
    p_quotation_id uuid
)
RETURNS numeric
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$

    SELECT COALESCE(
        SUM(
            private.service_allocation_net_amount(a.id)
        ),
        0::numeric
    )
    FROM public.service_payment_allocations a
    WHERE a.quotation_id = p_quotation_id
    AND a.allocation_type = 'allocation';

$function$;


-- 9. Internal quotation financial summary.

CREATE FUNCTION private.service_quotation_financial_summary(
    p_quotation_id uuid
)
RETURNS TABLE (
    quotation_id uuid,
    quotation_total numeric,
    required_initial_payment numeric,
    net_paid numeric,
    outstanding_balance numeric,
    initial_payment_shortfall numeric,
    payment_status text
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$

    SELECT
        q.id,
        q.total_amount,
        q.required_initial_payment,
        f.net_paid,

        q.total_amount - f.net_paid,

        GREATEST(
            q.required_initial_payment - f.net_paid,
            0::numeric
        ),

        CASE
            WHEN f.net_paid < 0
                OR f.net_paid > q.total_amount
                THEN 'integrity_error'
            WHEN f.net_paid = q.total_amount
                THEN 'paid'
            WHEN f.net_paid = 0
                THEN 'unpaid'
            ELSE 'partially_paid'
        END

    FROM public.quotations q

    CROSS JOIN LATERAL (
        SELECT private.service_quotation_net_paid(q.id)
            AS net_paid
    ) f

    WHERE q.id = p_quotation_id;

$function$;


-- 10. Restrict all internal helper execution.

REVOKE ALL ON FUNCTION
    private.lock_service_integrity(),
    private.service_customer_is_eligible(uuid, text),
    private.service_quotation_item_subtotal(uuid),
    private.service_payment_reversed_amount(uuid),
    private.service_allocation_net_amount(uuid),
    private.service_payment_net_allocated(uuid),
    private.service_payment_available_amount(uuid),
    private.service_quotation_net_paid(uuid),
    private.service_quotation_financial_summary(uuid)
FROM PUBLIC, anon, authenticated,
     service_role, bynatek_enquiry_gateway;


COMMENT ON FUNCTION private.lock_service_integrity()
IS
    'Acquires shared customer identity lock followed by Services integrity lock.';

COMMENT ON FUNCTION
    private.service_quotation_financial_summary(uuid)
IS
    'Internal financial projection based on verified allocations and linked reversals.';

COMMIT;
