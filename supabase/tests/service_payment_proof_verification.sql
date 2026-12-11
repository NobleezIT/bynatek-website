BEGIN;
CREATE TEMP TABLE proof_quotes(department text, quotation_id uuid, request_id uuid);
DO $fixture$
DECLARE
    actor uuid; customer uuid; category uuid; service uuid; request uuid; quote uuid;
    dept text; tag text; name text; fixture_email text;
BEGIN
    SELECT s.id INTO STRICT actor FROM public.staff_profiles s
    JOIN public.staff_roles sr ON sr.staff_id=s.id JOIN public.roles ro ON ro.id=sr.role_id
    WHERE s.is_active AND ro.slug='super_admin' LIMIT 1;
    PERFORM set_config('request.jwt.claim.sub',actor::text,true);


    FOREACH dept IN ARRAY ARRAY['professional_services','it_solutions'] LOOP
        tag:=gen_random_uuid()::text;
        name:='Payment Proof QA '||tag;
        fixture_email:=tag||'@example.invalid';
        customer:=public.create_customer('individual', name, 'manual', p_email=>fixture_email);
        PERFORM public.assign_customer_department(customer,dept);
        category := public.create_service_category(dept,'QA '||tag,'qa-'||tag,NULL,0);
        service := public.create_service_catalog_entry(dept,category,'QA '||tag,'qa-'||tag,'Synthetic service',0,
            ARRAY[]::text[],CASE dept WHEN 'it_solutions' THEN 'computer-support' ELSE 'data-analytics' END,ARRAY['remote','onsite']);
        PERFORM public.set_service_catalog_status(service,(SELECT updated_at FROM public.service_catalog WHERE id=service),'published');
        request := public.create_service_request(dept,service,'individual',name,NULL,fixture_email,NULL,'Synthetic request','{}',
            'remote',NULL,NULL,NULL,NULL,'test-v1',now());
        PERFORM public.review_service_request(request,(SELECT updated_at FROM public.service_requests WHERE id=request),'under_review',NULL);
        PERFORM public.link_service_request_customer(request,(SELECT updated_at FROM public.service_requests WHERE id=request),customer);
        PERFORM public.review_service_request(request,(SELECT updated_at FROM public.service_requests WHERE id=request),'quotation_pending',NULL);
        quote := public.prepare_and_issue_service_quotation(request,(SELECT updated_at FROM public.service_requests WHERE id=request),
            NULL,NULL,'Synthetic scope','One week','Synthetic terms','After delivery',clock_timestamp()+interval '7 days',
            '[{"description":"Synthetic work","quantity":1,"unit_price":100}]',0,0,0);
        PERFORM public.resolve_service_quotation(quote,(SELECT updated_at FROM public.quotations WHERE id=quote),
            'accepted',NULL,'email','Synthetic acceptance');

        INSERT INTO proof_quotes VALUES(dept,quote,request);
    END LOOP;
END;
$fixture$;

DO $staff$
DECLARE
    q uuid := (SELECT quotation_id FROM proof_quotes WHERE department='it_solutions');
    a uuid := nullif(current_setting('request.jwt.claim.sub',true),'')::uuid;
    proof uuid;
BEGIN
    proof:=public.issue_service_payment_proof_link('it_solutions',q,repeat('a',64));
    PERFORM public.issue_service_payment_proof_link('it_solutions',q,repeat('b',64));
    BEGIN
        PERFORM public.issue_service_payment_proof_link('professional_services',q,repeat('c',64));
        RAISE EXCEPTION 'Wrong-department issue was allowed';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
    IF has_table_privilege('anon','private.service_payment_proofs','SELECT')
        OR has_table_privilege('authenticated','private.service_payment_proofs','SELECT')
        OR has_table_privilege('bynatek_enquiry_gateway','private.service_payment_proofs','SELECT')
        OR has_function_privilege('anon','public.download_service_payment_proof(text,uuid)','EXECUTE')
        OR has_function_privilege('authenticated','public.submit_service_payment_proof(text,text,bytea)','EXECUTE')
    THEN RAISE EXCEPTION 'Proof storage or RPC exposure'; END IF;
    IF EXISTS(SELECT 1 FROM public.list_service_payment_proofs('it_solutions',ARRAY[q]))
    THEN RAISE EXCEPTION 'Unused links appeared as uploaded proof'; END IF;
END;
$staff$;
ROLLBACK;
SELECT 'PASS: quotation-scoped issuance, private storage permissions, and unused-link visibility' AS result;
