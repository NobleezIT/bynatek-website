BEGIN;
SET LOCAL ROLE authenticated;
DO $$
DECLARE
 manager uuid := '586cc74e-a906-4a23-bedc-e75fba1e3a92';
 admin uuid := '0b4d0731-0d8b-42dd-9f2c-88afc8bb7361';
 finance uuid := 'ab64e9cf-e7f7-4b2a-a77d-eea70e91a74b';
 actor uuid; dept text; cid uuid; sid uuid; stamp timestamptz; payload jsonb;
 suffix text := replace(gen_random_uuid()::text,'-',''); n integer := 0;
BEGIN
 FOREACH dept IN ARRAY ARRAY['professional_services','it_solutions'] LOOP
  PERFORM set_config('request.jwt.claim.sub',manager::text,true);
  PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',manager,'role','authenticated')::text,true);
  cid := public.create_service_category(dept,'Verification '||suffix,'verification-'||suffix,'Rollback fixture',0);
  payload := public.list_service_categories(dept,cid);
  IF jsonb_array_length(payload) <> 1 OR payload->0->>'id' IS DISTINCT FROM cid::text THEN RAISE EXCEPTION 'Category creation/read failed'; END IF; n:=n+1;
  stamp := (payload->0->>'updated_at')::timestamptz;
  PERFORM public.update_service_category(cid,stamp,'Updated '||suffix,'verification-'||suffix,'Rollback fixture',1);
  IF public.list_service_categories(dept,cid)->0->>'name' IS DISTINCT FROM 'Updated '||suffix THEN RAISE EXCEPTION 'Category update failed'; END IF; n:=n+1;
  BEGIN
   PERFORM public.update_service_category(cid,stamp-interval '1 day','Invalid','verification-'||suffix,NULL,0);
   RAISE EXCEPTION 'Stale update accepted';
  EXCEPTION WHEN serialization_failure THEN n:=n+1; END;
  sid := public.create_service_catalog_entry(dept,cid,'Verification '||suffix,'verification-'||suffix,'Rollback fixture',0,ARRAY[]::text[],CASE WHEN dept='professional_services' THEN 'data-analytics' ELSE 'computer-support' END,ARRAY['remote','onsite']);
  payload := public.list_service_catalog(dept,sid);
  IF payload->0->>'status' IS DISTINCT FROM 'draft' THEN RAISE EXCEPTION 'Draft creation failed'; END IF; n:=n+1;
  PERFORM public.set_service_catalog_status(sid,(payload->0->>'updated_at')::timestamptz,'published');
  IF public.list_service_catalog(dept,sid)->0->>'status' IS DISTINCT FROM 'published' THEN RAISE EXCEPTION 'Publication failed'; END IF; n:=n+1;
  BEGIN
   PERFORM public.set_service_category_active(cid,(public.list_service_categories(dept,cid)->0->>'updated_at')::timestamptz,false);
   RAISE EXCEPTION 'Published category deactivated';
  EXCEPTION WHEN check_violation THEN n:=n+1; END;
  FOREACH actor IN ARRAY ARRAY[finance,'0d53e4fe-c822-41ff-b798-56c9adae7f21'::uuid,'1966b58c-388c-4eab-9fc4-4ca818bc87c6'::uuid,'d61a43ad-4ca5-4887-9a4b-3751287f10f3'::uuid] LOOP
   PERFORM set_config('request.jwt.claim.sub',actor::text,true);
   PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',actor,'role','authenticated')::text,true);
   BEGIN
    PERFORM public.list_service_categories(dept,cid); RAISE EXCEPTION 'Unauthorised catalogue read';
   EXCEPTION WHEN insufficient_privilege THEN n:=n+1; END;
   BEGIN
    PERFORM public.create_service_category(dept,'Denied','denied-'||suffix,NULL,0); RAISE EXCEPTION 'Unauthorised catalogue write';
   EXCEPTION WHEN insufficient_privilege THEN n:=n+1; END;
  END LOOP;
  PERFORM set_config('request.jwt.claim.sub',admin::text,true);
  PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',admin,'role','authenticated')::text,true);
  IF public.list_service_catalog(dept,sid)->0->>'id' IS DISTINCT FROM sid::text THEN RAISE EXCEPTION 'Admin read failed'; END IF; n:=n+1;
  PERFORM set_config('request.jwt.claim.sub',finance::text,true);
  PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',finance,'role','authenticated')::text,true);
  PERFORM public.list_service_payments(dept); n:=n+1;
  BEGIN
   PERFORM id FROM public.service_catalog LIMIT 1; RAISE EXCEPTION 'Direct table read allowed';
  EXCEPTION WHEN insufficient_privilege THEN n:=n+1; END;
 END LOOP;
 IF n<>34 THEN RAISE EXCEPTION 'Unexpected assertion count %',n; END IF;
 PERFORM set_config('bynatek.test.suffix',suffix,true);
END $$;
RESET ROLE;
DO $$
DECLARE n integer;
BEGIN
 SELECT count(*) INTO n FROM public.audit_logs a JOIN public.service_categories c ON a.entity_id=c.id WHERE c.slug='verification-'||current_setting('bynatek.test.suffix') AND a.actor_id='586cc74e-a906-4a23-bedc-e75fba1e3a92' AND a.action='SERVICE_CATEGORY_CREATED';
 IF n<>2 THEN RAISE EXCEPTION 'Audit attribution failed: %',n; END IF;
END $$;
SET CONSTRAINTS ALL IMMEDIATE;
ROLLBACK;
SELECT '35 catalogue runtime/security assertions passed; transaction rolled back' AS result;
