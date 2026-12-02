BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- Step 20.4.6: Customer Management Database Integrity
-- =====================================================


-- =====================================================
-- 1. CUSTOMER INDEXES
-- =====================================================

-- Duplicate detection

CREATE INDEX customers_email_idx
    ON public.customers (email)
    WHERE email IS NOT NULL;

CREATE INDEX customers_phone_idx
    ON public.customers (phone)
    WHERE phone IS NOT NULL;

CREATE INDEX customers_normalised_name_idx
    ON public.customers (
        lower(
            regexp_replace(
                btrim(full_name),
                '[[:space:]]+',
                ' ',
                'g'
            )
        )
    );

CREATE INDEX customers_normalised_organisation_idx
    ON public.customers (
        lower(
            regexp_replace(
                btrim(organisation_name),
                '[[:space:]]+',
                ' ',
                'g'
            )
        )
    )
    WHERE organisation_name IS NOT NULL;


-- Customer filtering and ordering

CREATE INDEX customers_status_created_at_idx
    ON public.customers (
        status,
        created_at DESC
    );

CREATE INDEX customers_created_at_idx
    ON public.customers (created_at DESC);


-- Duplicate merge relationships

CREATE INDEX customers_merged_into_idx
    ON public.customers (merged_into_customer_id)
    WHERE merged_into_customer_id IS NOT NULL;


-- =====================================================
-- 2. CUSTOMER DEPARTMENT INDEXES
-- =====================================================

CREATE INDEX customer_departments_active_department_idx
    ON public.customer_departments (
        department,
        customer_id
    )
    WHERE is_active = true;


-- =====================================================
-- 3. CONTACT ENQUIRY INDEXES
-- =====================================================

CREATE INDEX contact_enquiries_customer_idx
    ON public.contact_enquiries (customer_id)
    WHERE customer_id IS NOT NULL;

CREATE INDEX contact_enquiries_department_status_idx
    ON public.contact_enquiries (
        department,
        status,
        created_at DESC
    );

CREATE INDEX contact_enquiries_status_created_at_idx
    ON public.contact_enquiries (
        status,
        created_at DESC
    );

CREATE INDEX contact_enquiries_assigned_to_idx
    ON public.contact_enquiries (assigned_to)
    WHERE assigned_to IS NOT NULL;

CREATE INDEX contact_enquiries_created_at_idx
    ON public.contact_enquiries (created_at DESC);

CREATE INDEX contact_enquiries_email_idx
    ON public.contact_enquiries (email)
    WHERE email IS NOT NULL;

CREATE INDEX contact_enquiries_phone_idx
    ON public.contact_enquiries (phone)
    WHERE phone IS NOT NULL;


-- =====================================================
-- 4. CUSTOMER REGISTRATION REQUEST INDEXES
-- =====================================================

CREATE INDEX registration_requests_status_created_at_idx
    ON public.customer_registration_requests (
        status,
        created_at DESC
    );

CREATE INDEX registration_requests_department_status_idx
    ON public.customer_registration_requests (
        department,
        status,
        created_at DESC
    );

CREATE INDEX registration_requests_requested_by_idx
    ON public.customer_registration_requests (
        requested_by,
        created_at DESC
    );

CREATE INDEX registration_requests_enquiry_idx
    ON public.customer_registration_requests (enquiry_id)
    WHERE enquiry_id IS NOT NULL;

CREATE INDEX registration_requests_customer_idx
    ON public.customer_registration_requests (customer_id)
    WHERE customer_id IS NOT NULL;

CREATE INDEX registration_requests_email_idx
    ON public.customer_registration_requests (email)
    WHERE email IS NOT NULL;

CREATE INDEX registration_requests_phone_idx
    ON public.customer_registration_requests (phone)
    WHERE phone IS NOT NULL;


-- =====================================================
-- 5. AUTOMATIC TIMESTAMP TRIGGERS
-- =====================================================

CREATE TRIGGER customers_updated_at
    BEFORE UPDATE ON public.customers
    FOR EACH ROW
    EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER customer_departments_updated_at
    BEFORE UPDATE ON public.customer_departments
    FOR EACH ROW
    EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER contact_enquiries_updated_at
    BEFORE UPDATE ON public.contact_enquiries
    FOR EACH ROW
    EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER registration_requests_updated_at
    BEFORE UPDATE ON public.customer_registration_requests
    FOR EACH ROW
    EXECUTE FUNCTION public.set_updated_at();


-- =====================================================
-- 6. CUSTOMER REFERENCE PROTECTION
-- =====================================================

CREATE FUNCTION private.protect_customer_reference()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
    IF NEW.customer_reference
        IS DISTINCT FROM OLD.customer_reference
    THEN
        RAISE EXCEPTION
            'Customer references cannot be modified.'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION
    private.protect_customer_reference()
FROM PUBLIC, anon, authenticated;

CREATE TRIGGER customers_protect_reference
    BEFORE UPDATE ON public.customers
    FOR EACH ROW
    EXECUTE FUNCTION private.protect_customer_reference();


-- =====================================================
-- 7. ENQUIRY REFERENCE PROTECTION
-- =====================================================

CREATE FUNCTION private.protect_enquiry_reference()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
    IF NEW.enquiry_reference
        IS DISTINCT FROM OLD.enquiry_reference
    THEN
        RAISE EXCEPTION
            'Enquiry references cannot be modified.'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION
    private.protect_enquiry_reference()
FROM PUBLIC, anon, authenticated;

CREATE TRIGGER contact_enquiries_protect_reference
    BEFORE UPDATE ON public.contact_enquiries
    FOR EACH ROW
    EXECUTE FUNCTION private.protect_enquiry_reference();


-- =====================================================
-- 8. REFERENCE FORMAT CONSTRAINTS
-- =====================================================

ALTER TABLE public.customers
    ADD CONSTRAINT customers_reference_format_check
    CHECK (
        customer_reference ~ '^BYN-CUS-[0-9]{6,19}$'
    );

ALTER TABLE public.contact_enquiries
    ADD CONSTRAINT contact_enquiries_reference_format_check
    CHECK (
        enquiry_reference ~ '^BYN-ENQ-[0-9]{6,19}$'
    );


-- =====================================================
-- 9. DOCUMENTATION
-- =====================================================

COMMENT ON FUNCTION private.protect_customer_reference()
IS 'Prevents modification of permanent customer references.';

COMMENT ON FUNCTION private.protect_enquiry_reference()
IS 'Prevents modification of permanent enquiry references.';

COMMIT;