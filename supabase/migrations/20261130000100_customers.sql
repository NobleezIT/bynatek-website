BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- Step 20.4.2: Customer Management Foundation
-- =====================================================

-- 1. Customer reference sequence

CREATE SEQUENCE public.customer_reference_seq
    AS BIGINT
    START WITH 1
    INCREMENT BY 1
    MINVALUE 1
    NO CYCLE;

REVOKE ALL ON SEQUENCE public.customer_reference_seq
FROM PUBLIC, anon, authenticated;


-- 2. Customers table

CREATE TABLE public.customers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    customer_reference TEXT NOT NULL UNIQUE
        DEFAULT (
            'BYN-CUS-' ||
            to_char(
                nextval(
                    'public.customer_reference_seq'::regclass
                ),
                'FM0000000000000000000'
            )
        ),

    customer_type TEXT NOT NULL,

    full_name TEXT NOT NULL,

    organisation_name TEXT,

    email TEXT,

    phone TEXT,

    state TEXT,

    city TEXT,

    status TEXT NOT NULL DEFAULT 'prospect',

    source TEXT NOT NULL,

    created_by UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    updated_by UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    archived_at TIMESTAMPTZ,

    archived_by UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    merged_into_customer_id UUID
        REFERENCES public.customers(id)
        ON DELETE RESTRICT,

    CONSTRAINT customers_type_check
        CHECK (
            customer_type IN (
                'individual',
                'organisation'
            )
        ),

    CONSTRAINT customers_full_name_check
        CHECK (
            full_name = btrim(full_name)
            AND char_length(full_name) BETWEEN 1 AND 150
        ),

    CONSTRAINT customers_organisation_check
        CHECK (
            (
                customer_type = 'individual'
                AND organisation_name IS NULL
            )
            OR
            (
                customer_type = 'organisation'
                AND organisation_name IS NOT NULL
                AND organisation_name = btrim(organisation_name)
                AND char_length(organisation_name)
                    BETWEEN 1 AND 200
            )
        ),

    CONSTRAINT customers_email_check
        CHECK (
            email IS NULL
            OR (
                char_length(email) <= 254
                AND email = lower(btrim(email))
                AND email ~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'
            )
        ),

    CONSTRAINT customers_phone_check
        CHECK (
            phone IS NULL
            OR phone ~ '^\+[1-9][0-9]{7,14}$'
        ),

    CONSTRAINT customers_contact_check
        CHECK (
            email IS NOT NULL
            OR phone IS NOT NULL
        ),

    CONSTRAINT customers_state_check
        CHECK (
            state IS NULL
            OR (
                state = btrim(state)
                AND char_length(state) BETWEEN 1 AND 100
            )
        ),

    CONSTRAINT customers_city_check
        CHECK (
            city IS NULL
            OR (
                city = btrim(city)
                AND char_length(city) BETWEEN 1 AND 100
            )
        ),

    CONSTRAINT customers_status_check
        CHECK (
            status IN (
                'prospect',
                'active',
                'inactive',
                'archived'
            )
        ),

    CONSTRAINT customers_source_check
        CHECK (
            source IN (
                'contact_form',
                'academy',
                'professional_services',
                'it_solutions',
                'find_an_expert',
                'whatsapp',
                'phone',
                'email',
                'walk_in',
                'referral',
                'manual',
                'other'
            )
        ),

    CONSTRAINT customers_archive_check
        CHECK (
            (
                status = 'archived'
                AND archived_at IS NOT NULL
                AND archived_by IS NOT NULL
            )
            OR
            (
                status <> 'archived'
                AND archived_at IS NULL
                AND archived_by IS NULL
            )
        ),

    CONSTRAINT customers_merge_check
        CHECK (
            merged_into_customer_id IS NULL
            OR (
                merged_into_customer_id <> id
                AND status = 'archived'
            )
        )
);


-- 3. Customer reference generation
-- Minimum six digits, expandable without truncation.

CREATE FUNCTION private.generate_customer_reference()
RETURNS TEXT
LANGUAGE plpgsql
VOLATILE
SET search_path = ''
AS $$
DECLARE
    reference_number TEXT;
BEGIN
    reference_number := nextval(
        'public.customer_reference_seq'::regclass
    )::TEXT;

    RETURN 'BYN-CUS-' ||
        lpad(
            reference_number,
            greatest(6, char_length(reference_number)),
            '0'
        );
END;
$$;

REVOKE ALL ON FUNCTION private.generate_customer_reference()
FROM PUBLIC, anon, authenticated;

ALTER TABLE public.customers
    ALTER COLUMN customer_reference
    SET DEFAULT private.generate_customer_reference();


-- 4. Immediate security lockdown

ALTER TABLE public.customers
    ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.customers
FROM PUBLIC, anon, authenticated;


-- 5. Documentation

COMMENT ON TABLE public.customers IS
    'Central customer identity records for Bynatek Digital Limited.';

COMMENT ON COLUMN public.customers.customer_reference IS
    'Permanent customer reference generated from a database sequence.';

COMMENT ON COLUMN public.customers.merged_into_customer_id IS
    'Identifies the retained customer after an approved duplicate merge.';

COMMIT;