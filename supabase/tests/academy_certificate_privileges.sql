BEGIN;
-- Run in a test database with the certificate migration and staff fixture created.
-- Fixtures are synthetic, never the supplied register.
DO $$ BEGIN
  IF has_function_privilege('anon','public.verify_academy_certificate(text,text)','EXECUTE')
    OR has_function_privilege('authenticated','public.verify_academy_certificate(text,text)','EXECUTE')
    OR has_function_privilege('anon','public.import_academy_certificates(jsonb)','EXECUTE')
    OR has_table_privilege('bynatek_enquiry_gateway','private.academy_certificates','SELECT')
    OR has_table_privilege('authenticated','private.academy_certificates','SELECT')
  THEN RAISE EXCEPTION 'Unexpected certificate privilege'; END IF;
END $$;
ROLLBACK;
