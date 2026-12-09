BEGIN;
SET LOCAL lock_timeout='5s';
CREATE TEMP TABLE service_test_results(name text, passed boolean);
CREATE FUNCTION pg_temp.check_test(n text, ok boolean) RETURNS void LANGUAGE plpgsql AS $$ BEGIN IF ok IS DISTINCT FROM true THEN RAISE EXCEPTION 'Assertion failed: %',n; END IF; INSERT INTO service_test_results VALUES(n,true); END $$;
CREATE FUNCTION pg_temp.actor(a uuid) RETURNS void LANGUAGE plpgsql AS $$ BEGIN PERFORM set_config('request.jwt.claim.sub',a::text,true); PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',a,'role','authenticated')::text,true); END $$;
DO $$
DECLARE
 a uuid:='0b4d0731-0d8b-42dd-9f2c-88afc8bb7361'; m uuid:='586cc74e-a906-4a23-bedc-e75fba1e3a92'; f uuid:='ab64e9cf-e7f7-4b2a-a77d-eea70e91a74b';
 d text:='it_solutions'; s text:=gen_random_uuid()::text; c uuid; cat uuid; svc uuid; r uuid; q uuid; p uuid; al uuid; rev uuid; p2 uuid; q2 uuid; denied_role uuid; t timestamptz; v timestamptz:=now()+interval '7 days';
BEGIN
 PERFORM pg_temp.actor(a);
 c:=public.create_customer('individual','Synthetic Service '||s,'manual',p_email=>s||'@example.invalid');
 PERFORM public.assign_customer_department(c,d);
 PERFORM pg_temp.actor(m);
 cat:=public.create_service_category(d,'Test '||s,'test-'||s,NULL,0);
 svc:=public.create_service_catalog_entry(d,cat,'Test '||s,'test-'||s,'Synthetic service',0,ARRAY[]::text[],'computer-support',ARRAY['remote','onsite']);
 PERFORM public.set_service_catalog_status(svc,(SELECT updated_at FROM public.service_catalog WHERE id=svc),'published');
 r:=public.create_service_request(d,svc,'individual','Synthetic Service '||s,NULL,s||'@example.invalid',NULL,'Synthetic analytics request','{}'::jsonb,'remote',NULL,NULL,NULL,NULL,'test-v1',now());
 PERFORM pg_temp.check_test('Request initially unlinked',EXISTS(SELECT 1 FROM public.service_requests WHERE id=r AND customer_id IS NULL AND status='submitted'));
 PERFORM public.review_service_request(r,(SELECT updated_at FROM public.service_requests WHERE id=r),'under_review',NULL);
 PERFORM public.link_service_request_customer(r,(SELECT updated_at FROM public.service_requests WHERE id=r),c);
 PERFORM pg_temp.check_test('Canonical customer linked',EXISTS(SELECT 1 FROM public.service_requests WHERE id=r AND customer_id=c));
 PERFORM public.review_service_request(r,(SELECT updated_at FROM public.service_requests WHERE id=r),'quotation_pending',NULL);
 q:=public.create_service_quotation(r,(SELECT updated_at FROM public.service_requests WHERE id=r),'Synthetic scope','One week','Synthetic terms','50 percent initial',v);
 PERFORM public.save_service_quotation_draft(q,(SELECT updated_at FROM public.quotations WHERE id=q),'Synthetic scope','One week','Synthetic terms','50 percent initial',v,'[{"description":"Analytics","quantity":2,"unit_price":50}]'::jsonb,0,0,50);
 PERFORM pg_temp.check_test('Itemised total',EXISTS(SELECT 1 FROM public.quotations WHERE id=q AND total_amount=100 AND required_initial_payment=50));
 PERFORM public.issue_service_quotation(q,(SELECT updated_at FROM public.quotations WHERE id=q));

 -- Revision must supersede the issued original without changing its terms.
 q2:=public.create_service_quotation(r,(SELECT updated_at FROM public.service_requests WHERE id=r),'Revised scope','Two weeks','Revised terms','Initial payment',v);
 PERFORM public.save_service_quotation_draft(q2,(SELECT updated_at FROM public.quotations WHERE id=q2),'Revised scope','Two weeks','Revised terms','Initial payment',v,'[{"description":"Support","quantity":1,"unit_price":100}]'::jsonb,0,0,50);
 PERFORM public.issue_service_quotation(q2,(SELECT updated_at FROM public.quotations WHERE id=q2));
 PERFORM pg_temp.check_test('Original superseded',EXISTS(SELECT 1 FROM public.quotations WHERE id=q AND status='superseded' AND total_amount=100));
 PERFORM pg_temp.check_test('Revision linkage',EXISTS(SELECT 1 FROM public.quotations WHERE id=q2 AND previous_quotation_id=q AND revision_number=2 AND status='issued'));
 PERFORM public.resolve_service_quotation(q2,(SELECT updated_at FROM public.quotations WHERE id=q2),'accepted',NULL,'email','Synthetic acceptance');
 PERFORM pg_temp.actor(f);
 p:=public.record_service_payment(gen_random_uuid(),c,d,50,'bank_transfer',s,current_date,'Synthetic payment');
 BEGIN
  PERFORM public.verify_service_payment(p,(SELECT updated_at FROM public.service_payments WHERE id=p),'verified','Self verification');
  RAISE EXCEPTION 'Unexpected self verification success';
 EXCEPTION WHEN insufficient_privilege THEN PERFORM pg_temp.check_test('Finance self verification denied',true); END;
 PERFORM pg_temp.actor(a);
 PERFORM public.verify_service_payment(p,(SELECT updated_at FROM public.service_payments WHERE id=p),'verified','Independent confirmation');
 PERFORM pg_temp.actor(f);
 BEGIN
  PERFORM public.allocate_service_payment(p,q2,gen_random_uuid(),51,NULL);
  SET CONSTRAINTS ALL IMMEDIATE;
  RAISE EXCEPTION 'Unexpected over allocation success';
 EXCEPTION WHEN check_violation THEN PERFORM pg_temp.check_test('Over allocation denied',true); END;
 PERFORM pg_temp.check_test('Failed allocation leaves balance unchanged',private.service_quotation_net_paid(q2)=0);
 FOREACH denied_role IN ARRAY ARRAY['0d53e4fe-c822-41ff-b798-56c9adae7f21'::uuid,'1966b58c-388c-4eab-9fc4-4ca818bc87c6'::uuid,'d61a43ad-4ca5-4887-9a4b-3751287f10f3'::uuid,f,gen_random_uuid()] LOOP
  PERFORM pg_temp.actor(denied_role);
  BEGIN
   PERFORM public.list_service_requests(d,r);
   RAISE EXCEPTION 'Unexpected request read success';
  EXCEPTION WHEN insufficient_privilege THEN PERFORM pg_temp.check_test('Restricted request read: '||denied_role,true); END;
 END LOOP;
 PERFORM pg_temp.actor(m);
 PERFORM pg_temp.check_test('Department isolation',public.list_service_requests('professional_services',r)='[]'::jsonb);
END $$;
SET CONSTRAINTS ALL IMMEDIATE;
SELECT count(*) AS passed_checks, 'Extended assertions passed; rollback follows' AS result FROM service_test_results;
ROLLBACK;
