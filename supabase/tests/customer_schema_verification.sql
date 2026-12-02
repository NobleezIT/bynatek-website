-- BYNATEK DIGITAL LIMITED
-- Step 20.4.10(A)
-- Customer Management System: Schema Verification
-- Read-only: does not modify database records.

WITH expected_tables (table_name, expected_columns) AS (
    VALUES
        ('customers', 18),
        ('customer_departments', 8),
        ('contact_enquiries', 27),
        ('customer_registration_requests', 19)
),
table_checks AS (
    SELECT
        e.table_name,
        e.expected_columns,
        (
            SELECT COUNT(*)
            FROM information_schema.columns c
            WHERE c.table_schema = 'public'
              AND c.table_name = e.table_name
        ) AS actual_columns,
        COALESCE(
            (
                SELECT c.relrowsecurity
                FROM pg_class c
                JOIN pg_namespace n
                    ON n.oid = c.relnamespace
                WHERE n.nspname = 'public'
                  AND c.relname = e.table_name
            ),
            FALSE
        ) AS rls_enabled
    FROM expected_tables e
),
checks AS (

    SELECT
        table_name || ': column count' AS test,
        actual_columns = expected_columns AS passed
    FROM table_checks

    UNION ALL

    SELECT
        table_name || ': RLS enabled',
        rls_enabled
    FROM table_checks

    UNION ALL

    SELECT
        'Customer reference sequence',
        to_regclass(
            'public.customer_reference_seq'
        ) IS NOT NULL

    UNION ALL

    SELECT
        'Enquiry reference sequence',
        to_regclass(
            'public.enquiry_reference_seq'
        ) IS NOT NULL

    UNION ALL

    SELECT
        'Customer module: 29 indexes',
        COUNT(*) = 29
    FROM pg_indexes
    WHERE schemaname = 'public'
      AND tablename IN (
          SELECT table_name FROM expected_tables
      )

    UNION ALL

    SELECT
        'Customer module: 6 application triggers',
        COUNT(*) = 6
    FROM pg_trigger t
    JOIN pg_class c ON c.oid = t.tgrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
      AND c.relname IN (
          SELECT table_name FROM expected_tables
      )
      AND NOT t.tgisinternal

    UNION ALL

    SELECT
        'Customer module: 3 RLS policies',
        COUNT(*) = 3
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename IN (
          SELECT table_name FROM expected_tables
      )

    UNION ALL

    SELECT
        table_name || ': anonymous access denied',
        NOT has_table_privilege(
            'anon',
            'public.' || table_name,
            'SELECT, INSERT, UPDATE, DELETE,
             TRUNCATE, REFERENCES, TRIGGER'
        )
        AND NOT has_any_column_privilege(
            'anon',
            'public.' || table_name,
            'SELECT, INSERT, UPDATE, REFERENCES'
        )
    FROM expected_tables

    UNION ALL

    SELECT
        table_name || ': direct staff mutation denied',
        NOT has_table_privilege(
            'authenticated',
            'public.' || table_name,
            'INSERT, UPDATE, DELETE, TRUNCATE,
             REFERENCES, TRIGGER'
        )
        AND NOT has_any_column_privilege(
            'authenticated',
            'public.' || table_name,
            'INSERT, UPDATE, REFERENCES'
        )
    FROM expected_tables

    UNION ALL

    SELECT
        table_name || ': gateway table access denied',
        NOT has_table_privilege(
            'bynatek_enquiry_gateway',
            'public.' || table_name,
            'SELECT, INSERT, UPDATE, DELETE,
             TRUNCATE, REFERENCES, TRIGGER'
        )
        AND NOT has_any_column_privilege(
            'bynatek_enquiry_gateway',
            'public.' || table_name,
            'SELECT, INSERT, UPDATE, REFERENCES'
        )
    FROM expected_tables

    UNION ALL

    SELECT
        'Direct staff enquiry reads denied',
        NOT has_any_column_privilege(
            'authenticated',
            'public.contact_enquiries',
            'SELECT'
        )

    UNION ALL

    SELECT
        'Direct staff registration reads denied',
        NOT has_any_column_privilege(
            'authenticated',
            'public.customer_registration_requests',
            'SELECT'
        )

    UNION ALL

    SELECT
        'Direct staff customer reads available via RLS',
        has_table_privilege(
            'authenticated',
            'public.customers',
            'SELECT'
        )

    UNION ALL

    SELECT
        'Direct staff department reads available via RLS',
        has_table_privilege(
            'authenticated',
            'public.customer_departments',
            'SELECT'
        )

    UNION ALL

    SELECT
        'Gateway restricted role configuration',
        COUNT(*) = 1
    FROM pg_roles
    WHERE rolname = 'bynatek_enquiry_gateway'
      AND rolcanlogin
      AND NOT rolsuper
      AND NOT rolcreatedb
      AND NOT rolcreaterole
      AND NOT rolinherit
      AND NOT rolreplication
      AND NOT rolbypassrls

    UNION ALL

    SELECT
        'Gateway submission function executable',
        has_function_privilege(
            'bynatek_enquiry_gateway',
            'public.submit_contact_enquiry(uuid,text,text,text,text,text,boolean,text,text)',
            'EXECUTE'
        )

    UNION ALL

    SELECT
        'Anonymous gateway execution denied',
        NOT has_function_privilege(
            'anon',
            'public.submit_contact_enquiry(uuid,text,text,text,text,text,boolean,text,text)',
            'EXECUTE'
        )

    UNION ALL

    SELECT
        'Authenticated gateway execution denied',
        NOT has_function_privilege(
            'authenticated',
            'public.submit_contact_enquiry(uuid,text,text,text,text,text,boolean,text,text)',
            'EXECUTE'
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