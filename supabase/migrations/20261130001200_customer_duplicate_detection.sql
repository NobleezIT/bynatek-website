BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- Step 20.4.9(D2.1): Customer Duplicate Detection
-- =====================================================


-- =====================================================
-- 1. TEXT NORMALISATION
-- =====================================================

CREATE FUNCTION private.normalise_customer_text(
    p_value TEXT
)
RETURNS TEXT
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $$
    SELECT NULLIF(
        lower(
            regexp_replace(
                btrim(p_value),
                '[[:space:]]+',
                ' ',
                'g'
            )
        ),
        ''
    );
$$;


-- =====================================================
-- 2. CONTROLLED DUPLICATE DETECTION
-- =====================================================

CREATE FUNCTION public.find_customer_duplicates(
    p_full_name TEXT DEFAULT NULL,
    p_email TEXT DEFAULT NULL,
    p_phone TEXT DEFAULT NULL,
    p_organisation_name TEXT DEFAULT NULL,
    p_state TEXT DEFAULT NULL,
    p_city TEXT DEFAULT NULL,
    p_exclude_customer_id UUID DEFAULT NULL
)
RETURNS TABLE (
    customer_id UUID,
    customer_reference TEXT,
    customer_type TEXT,
    full_name TEXT,
    organisation_name TEXT,
    email TEXT,
    phone TEXT,
    state TEXT,
    city TEXT,
    customer_status TEXT,
    match_strength TEXT,
    match_priority INTEGER,
    matched_fields TEXT[]
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_full_name TEXT;
    v_email TEXT;
    v_phone TEXT;
    v_organisation_name TEXT;
    v_state TEXT;
    v_city TEXT;
BEGIN

    -- Verify that the caller has an authorised role.

    IF NOT (
        private.is_super_admin()
        OR private.has_role('academy_manager')
        OR private.has_role('services_manager')
        OR private.has_role('expert_coordinator')
    )
    THEN
        RAISE EXCEPTION
            'Customer duplicate search is not authorised.'
            USING ERRCODE = '42501';
    END IF;


    -- Normalise submitted search information.

    v_full_name :=
        private.normalise_customer_text(p_full_name);

    v_email :=
        NULLIF(lower(btrim(p_email)), '');

    v_phone :=
        private.normalise_customer_phone(p_phone);

    v_organisation_name :=
        private.normalise_customer_text(
            p_organisation_name
        );

    v_state :=
        private.normalise_customer_text(p_state);

    v_city :=
        private.normalise_customer_text(p_city);


    -- Require at least one identifying field.

    IF v_full_name IS NULL
        AND v_email IS NULL
        AND v_phone IS NULL
        AND v_organisation_name IS NULL
    THEN
        RAISE EXCEPTION
            'At least one identifying field is required.'
            USING ERRCODE = '22023';
    END IF;


    -- Identify authorised potential matches.

    RETURN QUERY

    WITH candidates AS (

        SELECT
            c.id,
            c.customer_reference,
            c.customer_type,
            c.full_name,
            c.organisation_name,
            c.email,
            c.phone,
            c.state,
            c.city,
            c.status,

            (
                v_email IS NOT NULL
                AND c.email = v_email
            ) AS email_match,

            (
                v_phone IS NOT NULL
                AND c.phone = v_phone
            ) AS phone_match,

            (
                v_full_name IS NOT NULL
                AND private.normalise_customer_text(
                    c.full_name
                ) = v_full_name
            ) AS name_match,

            (
                v_organisation_name IS NOT NULL
                AND private.normalise_customer_text(
                    c.organisation_name
                ) = v_organisation_name
            ) AS organisation_match,

            (
                v_state IS NOT NULL
                AND private.normalise_customer_text(
                    c.state
                ) = v_state
            ) AS state_match,

            (
                v_city IS NOT NULL
                AND private.normalise_customer_text(
                    c.city
                ) = v_city
            ) AS city_match

        FROM public.customers AS c

        WHERE
            (
                p_exclude_customer_id IS NULL
                OR c.id <> p_exclude_customer_id
            )

            AND private.can_view_customer_full(c.id)

            AND (
                (
                    v_email IS NOT NULL
                    AND c.email = v_email
                )
                OR
                (
                    v_phone IS NOT NULL
                    AND c.phone = v_phone
                )
                OR
                (
                    v_full_name IS NOT NULL
                    AND private.normalise_customer_text(
                        c.full_name
                    ) = v_full_name
                )
                OR
                (
                    v_organisation_name IS NOT NULL
                    AND private.normalise_customer_text(
                        c.organisation_name
                    ) = v_organisation_name
                )
            )

    ),

    scored AS (

        SELECT
            ca.*,

            CASE

                WHEN ca.email_match
                    AND ca.phone_match
                THEN 4

                WHEN ca.email_match
                    OR ca.phone_match
                THEN 3

                WHEN ca.name_match
                    AND (
                        ca.state_match
                        OR ca.city_match
                    )
                THEN 2

                WHEN ca.organisation_match
                THEN 2

                WHEN ca.name_match
                THEN 1

                ELSE 0

            END AS score

        FROM candidates AS ca

    )

    SELECT
        s.id,
        s.customer_reference,
        s.customer_type,
        s.full_name,
        s.organisation_name,
        s.email,
        s.phone,
        s.state,
        s.city,
        s.status,

        CASE s.score

            WHEN 4 THEN 'very_strong'
            WHEN 3 THEN 'strong'
            WHEN 2 THEN 'moderate'
            WHEN 1 THEN 'weak'

            ELSE 'none'

        END::TEXT,

        s.score,

        array_remove(
            ARRAY[
                CASE
                    WHEN s.email_match
                    THEN 'email'
                END,

                CASE
                    WHEN s.phone_match
                    THEN 'phone'
                END,

                CASE
                    WHEN s.name_match
                    THEN 'full_name'
                END,

                CASE
                    WHEN s.organisation_match
                    THEN 'organisation_name'
                END,

                CASE
                    WHEN s.state_match
                    THEN 'state'
                END,

                CASE
                    WHEN s.city_match
                    THEN 'city'
                END
            ]::TEXT[],
            NULL
        )

    FROM scored AS s

    WHERE s.score > 0

    ORDER BY
        s.score DESC,
        s.customer_reference ASC

    LIMIT 50;

END;
$$;


-- =====================================================
-- 3. RESTRICT FUNCTION EXECUTION
-- =====================================================

REVOKE ALL ON FUNCTION
    private.normalise_customer_text(TEXT)
FROM PUBLIC, anon, authenticated;


REVOKE ALL ON FUNCTION
    public.find_customer_duplicates(
        TEXT, TEXT, TEXT, TEXT,
        TEXT, TEXT, UUID
    )
FROM PUBLIC, anon, authenticated;


GRANT EXECUTE ON FUNCTION
    public.find_customer_duplicates(
        TEXT, TEXT, TEXT, TEXT,
        TEXT, TEXT, UUID
    )
TO authenticated;


-- =====================================================
-- 4. DOCUMENTATION
-- =====================================================

COMMENT ON FUNCTION
    private.normalise_customer_text(TEXT)
IS 'Normalises customer identity text for deterministic duplicate matching.';


COMMENT ON FUNCTION
    public.find_customer_duplicates(
        TEXT, TEXT, TEXT, TEXT,
        TEXT, TEXT, UUID
    )
IS 'Returns potential duplicate customers within the authenticated staff member authorised customer scope. Does not modify records.';

COMMIT;