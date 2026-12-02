-- BYNATEK DIGITAL LIMITED
-- Step 20.4.10(B)
-- Administration Foundation: Security Regression
-- Read-only verification.

WITH expected_tables (table_name) AS (
    VALUES
        ('staff_profiles'),
        ('roles'),
        ('staff_roles'),
        ('audit_logs')
),
expected_roles (slug) AS (
    VALUES
        ('super_admin'),
        ('academy_manager'),
        ('services_manager'),
        ('expert_coordinator'),
        ('content_manager'),
        ('finance_officer')
),
expected_helpers (signature) AS (
    VALUES
        ('private.is_active_staff()'),
        ('private.has_role(text)'),
        ('private.is_super_admin()')
),
checks AS (

    SELECT
        e.table_name || ': RLS enabled' AS test,
        EXISTS (
            SELECT 1
            FROM pg_class c
            JOIN pg_namespace n
                ON n.oid = c.relnamespace
            WHERE n.nspname = 'public'
              AND c.relname = e.table_name
              AND c.relrowsecurity
        ) AS passed
    FROM expected_tables e

    UNION ALL

    SELECT
        e.table_name || ': anonymous access denied',
        NOT has_table_privilege(
            'anon',
            'public.' || e.table_name,
            'SELECT, INSERT, UPDATE, DELETE,
             TRUNCATE, REFERENCES, TRIGGER'
        )
        AND NOT has_any_column_privilege(
            'anon',
            'public.' || e.table_name,
            'SELECT, INSERT, UPDATE, REFERENCES'
        )
    FROM expected_tables e

    UNION ALL

    SELECT
        e.table_name || ': gateway access denied',
        NOT has_table_privilege(
            'bynatek_enquiry_gateway',
            'public.' || e.table_name,
            'SELECT, INSERT, UPDATE, DELETE,
             TRUNCATE, REFERENCES, TRIGGER'
        )
        AND NOT has_any_column_privilege(
            'bynatek_enquiry_gateway',
            'public.' || e.table_name,
            'SELECT, INSERT, UPDATE, REFERENCES'
        )
    FROM expected_tables e

    UNION ALL

    SELECT
        'Role exists: ' || e.slug,
        EXISTS (
            SELECT 1
            FROM public.roles r
            WHERE r.slug = e.slug
        )
    FROM expected_roles e

    UNION ALL

    SELECT
        'Exactly six established staff roles',
        COUNT(*) = 6
    FROM public.roles

    UNION ALL

    SELECT
        'At least one active super administrator',
        EXISTS (
            SELECT 1
            FROM public.staff_profiles sp
            JOIN public.staff_roles sr
                ON sr.staff_id = sp.id
            JOIN public.roles r
                ON r.id = sr.role_id
            WHERE sp.is_active = TRUE
              AND r.slug = 'super_admin'
        )

    UNION ALL

    SELECT
        'Security definer: ' || e.signature,
        EXISTS (
            SELECT 1
            FROM pg_proc p
            WHERE p.oid = to_regprocedure(e.signature)
              AND p.prosecdef
              AND p.provolatile = 's'
        )
    FROM expected_helpers e

    UNION ALL

    SELECT
        'Authenticated execution: ' || e.signature,
        has_function_privilege(
            'authenticated',
            e.signature,
            'EXECUTE'
        )
    FROM expected_helpers e

    UNION ALL

    SELECT
        'Anonymous execution denied: ' || e.signature,
        NOT has_function_privilege(
            'anon',
            e.signature,
            'EXECUTE'
        )
    FROM expected_helpers e

    UNION ALL

    SELECT
        'Gateway execution denied: ' || e.signature,
        NOT has_function_privilege(
            'bynatek_enquiry_gateway',
            e.signature,
            'EXECUTE'
        )
    FROM expected_helpers e

    UNION ALL

    SELECT
        'Anonymous private schema access denied',
        NOT has_schema_privilege(
            'anon', 'private', 'USAGE'
        )

    UNION ALL

    SELECT
        'Gateway private schema access denied',
        NOT has_schema_privilege(
            'bynatek_enquiry_gateway',
            'private',
            'USAGE'
        )

    UNION ALL

    SELECT
        'Direct staff audit mutations denied',
        NOT has_table_privilege(
            'authenticated',
            'public.audit_logs',
            'INSERT, UPDATE, DELETE, TRUNCATE'
        )
        AND NOT has_any_column_privilege(
            'authenticated',
            'public.audit_logs',
            'INSERT, UPDATE'
        )

    UNION ALL

    SELECT
        'Original administration RLS policies preserved',
        COUNT(*) = 10
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename IN (
          SELECT table_name FROM expected_tables
      )

    UNION ALL

    SELECT
        'Staff profile timestamp trigger preserved',
        EXISTS (
            SELECT 1
            FROM pg_trigger t
            WHERE t.tgrelid =
                'public.staff_profiles'::regclass
              AND t.tgfoid =
                'public.set_updated_at()'::regprocedure
              AND NOT t.tgisinternal
              AND t.tgenabled IN ('O', 'A')
        )

    UNION ALL

    SELECT
        'Original administrator creation audit preserved',
        EXISTS (
            SELECT 1
            FROM public.audit_logs
            WHERE action = 'INITIAL_ADMIN_CREATED'
        )
)
SELECT
    COUNT(*) AS total_tests,
    COUNT(*) FILTER (
        WHERE passed IS TRUE
    ) AS passed_tests,
    COUNT(*) FILTER (
        WHERE passed IS NOT TRUE
    ) AS failed_tests,
    COALESCE(
        STRING_AGG(
            test,
            '; ' ORDER BY test
        ) FILTER (
            WHERE passed IS NOT TRUE
        ),
        'None'
    ) AS failed_checks
FROM checks;