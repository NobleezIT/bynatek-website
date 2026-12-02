BEGIN;

CREATE TEMP TABLE correction_results (
    test_name TEXT,
    passed BOOLEAN
);

-- Use the existing active Super Administrator
-- as the simulated authenticated identity.

SELECT set_config(
    'request.jwt.claim.sub',
    (
        SELECT sp.id::TEXT
        FROM public.staff_profiles sp
        JOIN public.staff_roles sr
            ON sr.staff_id = sp.id
        JOIN public.roles r
            ON r.id = sr.role_id
        WHERE sp.is_active
        AND r.slug = 'super_admin'
        LIMIT 1
    ),
    true
);

-- =====================================================
-- 1. NORMALISATION
-- =====================================================

INSERT INTO correction_results VALUES
(
    'Normalise uppercase text',
    private.normalise_customer_text('AHMAD MUSA')
        = 'ahmad musa'
),
(
    'Normalise surrounding spaces',
    private.normalise_customer_text('  Ahmad Musa  ')
        = 'ahmad musa'
),
(
    'Normalise repeated spaces',
    private.normalise_customer_text('Ahmad    Musa')
        = 'ahmad musa'
),
(
    'Normalise tabs and newlines',
    private.normalise_customer_text(E'\tAhmad\nMusa\t')
        = 'ahmad musa'
),
(
    'Normalise whitespace-only input',
    private.normalise_customer_text(E' \t\n ') IS NULL
),
(
    'Normalise NULL input',
    private.normalise_customer_text(NULL) IS NULL
);


-- =====================================================
-- 2. INDEX INTEGRITY
-- =====================================================

INSERT INTO correction_results
SELECT
    'Corrected customer name index',
    EXISTS (
        SELECT 1
        FROM pg_indexes
        WHERE schemaname = 'public'
        AND indexname = 'customers_normalised_name_idx'
        AND indexdef LIKE '%normalise_customer_text%'
    );

INSERT INTO correction_results
SELECT
    'Corrected organisation index',
    EXISTS (
        SELECT 1
        FROM pg_indexes
        WHERE schemaname = 'public'
        AND indexname =
            'customers_normalised_organisation_idx'
        AND indexdef LIKE '%normalise_customer_text%'
    );

INSERT INTO correction_results
SELECT
    'Numeric reference index exists',
    EXISTS (
        SELECT 1
        FROM pg_indexes
        WHERE schemaname = 'public'
        AND indexname = 'customers_reference_number_idx'
    );


-- =====================================================
-- 3. FUNCTION EXECUTION SECURITY
-- =====================================================

INSERT INTO correction_results VALUES
(
    'Anonymous timestamp execution denied',
    NOT has_function_privilege(
        'anon',
        'public.set_updated_at()',
        'EXECUTE'
    )
),
(
    'Authenticated timestamp execution denied',
    NOT has_function_privilege(
        'authenticated',
        'public.set_updated_at()',
        'EXECUTE'
    )
),
(
    'Gateway timestamp execution denied',
    NOT has_function_privilege(
        'bynatek_enquiry_gateway',
        'public.set_updated_at()',
        'EXECUTE'
    )
),
(
    'Authenticated duplicate review execution allowed',
    has_function_privilege(
        'authenticated',
        'public.get_customer_duplicate_review(text,text,text,text,text,text,text,uuid)',
        'EXECUTE'
    )
),
(
    'Anonymous duplicate review execution denied',
    NOT has_function_privilege(
        'anon',
        'public.get_customer_duplicate_review(text,text,text,text,text,text,text,uuid)',
        'EXECUTE'
    )
),
(
    'Gateway duplicate review execution denied',
    NOT has_function_privilege(
        'bynatek_enquiry_gateway',
        'public.get_customer_duplicate_review(text,text,text,text,text,text,text,uuid)',
        'EXECUTE'
    )
);


-- =====================================================
-- 4. DUPLICATE REVIEW WORKFLOW
-- =====================================================

DO $$
DECLARE
    v_marker TEXT := gen_random_uuid()::TEXT;
    v_name TEXT;
    v_email TEXT;
    v_first UUID;
    v_second UUID;
    v_review JSONB;
    v_token TEXT;
    v_fresh_token TEXT;
    v_rejected BOOLEAN;
BEGIN

    v_name := 'Correction Test ' || v_marker;
    v_email := v_marker || '@example.invalid';

    v_first := public.create_customer(
        p_customer_type => 'individual',
        p_full_name => v_name,
        p_source => 'manual',
        p_email => v_email
    );

    INSERT INTO correction_results VALUES
    ('Create initial customer', v_first IS NOT NULL);

    v_review := public.get_customer_duplicate_review(
        p_customer_type => 'individual',
        p_full_name => v_name,
        p_email => v_email
    );

    v_token := v_review->>'review_token';

    INSERT INTO correction_results VALUES
    (
        'Duplicate candidate detected',
        (v_review->>'match_count')::INTEGER = 1
    ),
    (
        'Valid SHA-256 review token',
        length(v_token) = 64
    );

    -- A reason alone must not bypass review.

    v_rejected := false;

    BEGIN

        PERFORM public.create_customer(
            p_customer_type => 'individual',
            p_full_name => v_name,
            p_source => 'manual',
            p_email => v_email,
            p_duplicate_review_reason =>
                'verified_shared_contact'
        );

    EXCEPTION
        WHEN SQLSTATE 'P0001' THEN
            v_rejected := true;
    END;

    INSERT INTO correction_results VALUES
    (
        'Duplicate creation without token rejected',
        v_rejected
    );

    -- A token must be bound to the proposed identity.

    v_rejected := false;

    BEGIN

        PERFORM public.create_customer(
            p_customer_type => 'individual',
            p_full_name => v_name || ' Changed',
            p_source => 'manual',
            p_email => v_email,
            p_duplicate_review_reason =>
                'verified_shared_contact',
            p_duplicate_review_token => v_token
        );

    EXCEPTION
        WHEN SQLSTATE '40001' THEN
            v_rejected := true;
    END;

    INSERT INTO correction_results VALUES
    (
        'Changed identity invalidates review token',
        v_rejected
    );

    -- A valid review should permit creation.

    v_second := public.create_customer(
        p_customer_type => 'individual',
        p_full_name => v_name,
        p_source => 'manual',
        p_email => v_email,
        p_duplicate_review_reason =>
            'verified_shared_contact',
        p_duplicate_review_token => v_token
    );

    INSERT INTO correction_results VALUES
    (
        'Reviewed duplicate creation succeeds',
        v_second IS NOT NULL
        AND v_second <> v_first
    );

    -- The original token is now stale because
    -- the matching candidate set has changed.

    v_rejected := false;

    BEGIN

        PERFORM public.create_customer(
            p_customer_type => 'individual',
            p_full_name => v_name,
            p_source => 'manual',
            p_email => v_email,
            p_duplicate_review_reason =>
                'verified_shared_contact',
            p_duplicate_review_token => v_token
        );

    EXCEPTION
        WHEN SQLSTATE '40001' THEN
            v_rejected := true;
    END;

    INSERT INTO correction_results VALUES
    (
        'Stale candidate review rejected',
        v_rejected
    );

    v_review := public.get_customer_duplicate_review(
        p_customer_type => 'individual',
        p_full_name => v_name,
        p_email => v_email
    );

    v_fresh_token := v_review->>'review_token';

    INSERT INTO correction_results VALUES
    (
        'Updated candidate count',
        (v_review->>'match_count')::INTEGER = 2
    ),
    (
        'Candidate changes produce new token',
        v_fresh_token <> v_token
    );

END;
$$;


-- =====================================================
-- 5. TIMESTAMP TRIGGER PRESERVATION
-- =====================================================

INSERT INTO correction_results
SELECT
    'All five timestamp triggers preserved',
    COUNT(*) = 5
FROM information_schema.triggers
WHERE action_statement ILIKE '%set_updated_at%';


-- =====================================================
-- 6. CONSOLIDATED RESULTS
-- =====================================================

SELECT
    COUNT(*) AS total_tests,
    COUNT(*) FILTER (
        WHERE passed IS TRUE
    ) AS passed_tests,
    COUNT(*) FILTER (
        WHERE passed IS NOT TRUE
    ) AS failed_tests,
    COALESCE(
        string_agg(
            test_name,
            '; ' ORDER BY test_name
        ) FILTER (
            WHERE passed IS NOT TRUE
        ),
        'None'
    ) AS failed_checks
FROM correction_results;

ROLLBACK;