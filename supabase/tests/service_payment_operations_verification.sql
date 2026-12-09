DO $$ DECLARE f oid; sig text; role_name text; BEGIN
FOREACH sig IN ARRAY ARRAY['public.record_service_payment(uuid, uuid, text, numeric, text, text, date, text)','public.verify_service_payment(uuid, timestamptz, text, text)','public.allocate_service_payment(uuid, uuid, uuid, numeric, text)','public.reverse_service_payment(uuid, timestamptz, uuid, numeric, date, text, jsonb)'] LOOP
f:=to_regprocedure(sig);
IF f IS NULL OR NOT EXISTS(SELECT 1 FROM pg_proc WHERE oid=f AND prosecdef AND provolatile='v' AND 'search_path=""'=ANY(proconfig)) THEN RAISE EXCEPTION 'Invalid RPC configuration: %',sig; END IF;
IF NOT has_function_privilege('authenticated',f,'EXECUTE') THEN RAISE EXCEPTION 'Missing grant: %',sig; END IF;
FOREACH role_name IN ARRAY ARRAY['anon','service_role','bynatek_enquiry_gateway'] LOOP
IF has_function_privilege(role_name,f,'EXECUTE') THEN RAISE EXCEPTION 'Unexpected grant: % %',sig,role_name; END IF;
END LOOP;
IF EXISTS(SELECT 1 FROM pg_proc p CROSS JOIN LATERAL aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a WHERE p.oid=f AND a.grantee=0 AND a.privilege_type='EXECUTE') THEN RAISE EXCEPTION 'Public grant: %',sig; END IF;
END LOOP; END $$;
SELECT '4 RPC metadata checks passed; functional tests pending' AS result;
