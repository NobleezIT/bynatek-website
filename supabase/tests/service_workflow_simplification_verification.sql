BEGIN;
SET LOCAL lock_timeout = '5s';

DO $test$
DECLARE
    admin_id uuid;
    manager_id uuid;
    finance_id uuid;
    department text;
    tag text;
    customer_id uuid;
    category_id uuid;
    service_id uuid;
    request_id uuid;
    quote_id uuid;
    prior_quote uuid;
    pay uuid;
    allocation_id uuid;
    submission uuid;
    request_version timestamptz;
    quote_version timestamptz;
    payment_version timestamptz;
    valid_until timestamptz := clock_timestamp() + interval '7 days';
    items jsonb := '[{"description":"Synthetic service","quantity":2,"unit_price":50}]';
BEGIN
    SELECT s.id INTO STRICT admin_id FROM public.staff_profiles s JOIN public.staff_roles sr ON sr.staff_id=s.id
    JOIN public.roles r ON r.id=sr.role_id WHERE s.is_active AND r.slug='super_admin' LIMIT 1;
    SELECT s.id INTO STRICT manager_id FROM public.staff_profiles s JOIN public.staff_roles sr ON sr.staff_id=s.id
    JOIN public.roles r ON r.id=sr.role_id WHERE s.is_active AND r.slug='services_manager' AND s.id<>admin_id LIMIT 1;
    SELECT s.id INTO STRICT finance_id FROM public.staff_profiles s JOIN public.staff_roles sr ON sr.staff_id=s.id
    JOIN public.roles r ON r.id=sr.role_id WHERE s.is_active AND r.slug='finance_officer' AND s.id<>admin_id LIMIT 1;

    FOREACH department IN ARRAY ARRAY['professional_services','it_solutions'] LOOP
        tag := gen_random_uuid()::text;
        PERFORM set_config('request.jwt.claim.sub', admin_id::text, true);
        customer_id := public.create_customer('individual','Service automation QA '||tag,'manual',p_email=>tag||'@example.invalid');
        PERFORM public.assign_customer_department(customer_id,department);
        PERFORM set_config('request.jwt.claim.sub', manager_id::text, true);
        category_id := public.create_service_category(department,'QA '||tag,'qa-'||tag,NULL,0);
        service_id := public.create_service_catalog_entry(department,category_id,'QA '||tag,'qa-'||tag,
            'Synthetic service',0,ARRAY[]::text[],CASE department WHEN 'it_solutions' THEN 'computer-support' ELSE 'data-analytics' END,ARRAY['remote','onsite']);
        PERFORM public.set_service_catalog_status(service_id,(SELECT updated_at FROM public.service_catalog WHERE id=service_id),'published');
        request_id := public.create_service_request(department,service_id,'individual','Service automation QA '||tag,
            NULL,tag||'@example.invalid',NULL,'Synthetic request','{}','remote',NULL,NULL,NULL,NULL,'test-v1',now());
        PERFORM public.review_service_request(request_id,(SELECT updated_at FROM public.service_requests WHERE id=request_id),'under_review',NULL);
        PERFORM public.link_service_request_customer(request_id,(SELECT updated_at FROM public.service_requests WHERE id=request_id),customer_id);
        PERFORM public.review_service_request(request_id,(SELECT updated_at FROM public.service_requests WHERE id=request_id),'quotation_pending',NULL);
        SELECT updated_at INTO request_version FROM public.service_requests WHERE id=request_id;

        BEGIN
            PERFORM public.prepare_and_issue_service_quotation(request_id,request_version,NULL,NULL,
                'Synthetic scope','One week','Terms','After delivery',valid_until,items,0,0,101);
            RAISE EXCEPTION 'Invalid quotation unexpectedly issued';
        EXCEPTION WHEN check_violation THEN NULL;
        END;
        IF EXISTS (SELECT 1 FROM public.quotations WHERE service_request_id=request_id)
        THEN RAISE EXCEPTION 'Failed issue persisted draft'; END IF;

        prior_quote := public.prepare_and_issue_service_quotation(request_id,request_version,NULL,NULL,
            'Synthetic scope','One week','Terms','After delivery',valid_until,items,0,0,0);
        BEGIN
            PERFORM public.prepare_and_issue_service_quotation(request_id,request_version,NULL,NULL,
                'Synthetic scope','One week','Terms','After delivery',valid_until,items,0,0,0);
            RAISE EXCEPTION 'Stale quotation submit unexpectedly succeeded';
        EXCEPTION WHEN serialization_failure THEN NULL;
        END;

        quote_id := public.create_service_quotation(request_id,(SELECT updated_at FROM public.service_requests WHERE id=request_id),
            'Draft scope','One week','Terms','After delivery',valid_until);
        SELECT updated_at INTO quote_version FROM public.quotations WHERE id=quote_id;
        SELECT updated_at INTO request_version FROM public.service_requests WHERE id=request_id;
        PERFORM public.prepare_and_issue_service_quotation(request_id,request_version,quote_id,quote_version,
            'Revised scope','One week','Terms','After delivery',valid_until,items,0,0,0);

        IF NOT EXISTS (SELECT 1 FROM public.quotations WHERE id=prior_quote AND status='superseded' AND total_amount=100)
            OR NOT EXISTS (SELECT 1 FROM public.quotations WHERE id=quote_id AND status='issued' AND previous_quotation_id=prior_quote AND total_amount=100)
        THEN RAISE EXCEPTION 'Quotation or controlled revision did not issue'; END IF;
        PERFORM public.resolve_service_quotation(quote_id,(SELECT updated_at FROM public.quotations WHERE id=quote_id),
            'accepted',NULL,'email','Synthetic acceptance');
        PERFORM public.transition_service_delivery(request_id,(SELECT updated_at FROM public.service_requests WHERE id=request_id),'in_progress',NULL);

        pay := public.record_service_payment(gen_random_uuid(),customer_id,department,100,'cash',tag,current_date,'Synthetic receipt');
        SELECT updated_at INTO payment_version FROM public.service_payments WHERE id=pay;
        submission := gen_random_uuid();
        BEGIN
            PERFORM public.confirm_and_allocate_service_payment(pay,payment_version,submission,quote_id,100,'Delegated claim');
            RAISE EXCEPTION 'Delegated combined action unexpectedly succeeded';
        EXCEPTION WHEN insufficient_privilege THEN NULL;
        END;
        PERFORM set_config('request.jwt.claim.sub', admin_id::text, true);
        BEGIN
            PERFORM public.confirm_and_allocate_service_payment(pay,payment_version,submission,quote_id,101,'Synthetic receipt');
            SET CONSTRAINTS ALL IMMEDIATE;
            RAISE EXCEPTION 'Excess allocation unexpectedly succeeded';
        EXCEPTION WHEN check_violation THEN NULL;
        END;
        IF NOT EXISTS (SELECT 1 FROM public.service_payments WHERE id=pay AND verification_status='pending_verification')
            OR EXISTS (SELECT 1 FROM public.service_payment_allocations WHERE payment_id=pay)
        THEN RAISE EXCEPTION 'Failed allocation left partial financial records'; END IF;

        IF department='professional_services' THEN
            PERFORM public.transition_service_delivery(request_id,(SELECT updated_at FROM public.service_requests WHERE id=request_id),
                'completed','Synthetic delivery evidence');
            IF NOT EXISTS (SELECT 1 FROM public.service_requests WHERE id=request_id AND status='completed' AND closed_at IS NULL)
            THEN RAISE EXCEPTION 'Unsettled completed request closed'; END IF;
            allocation_id := public.confirm_and_allocate_service_payment(pay,payment_version,submission,quote_id,100,'Synthetic receipt');
            IF allocation_id IS DISTINCT FROM public.confirm_and_allocate_service_payment(
                pay,payment_version,submission,quote_id,100,'Synthetic receipt')
            THEN RAISE EXCEPTION 'Combined payment replay created a second allocation'; END IF;
        ELSE
            allocation_id := public.confirm_and_allocate_service_payment(pay,payment_version,submission,quote_id,100,'Synthetic receipt');
            IF NOT EXISTS (SELECT 1 FROM public.service_requests WHERE id=request_id AND status='in_progress' AND closed_at IS NULL)
            THEN RAISE EXCEPTION 'Paid but incomplete request closed'; END IF;
            PERFORM public.transition_service_delivery(request_id,(SELECT updated_at FROM public.service_requests WHERE id=request_id),
                'completed','Synthetic delivery evidence');
        END IF;

        IF NOT EXISTS (SELECT 1 FROM public.service_requests WHERE id=request_id AND status='closed'
                       AND completed_at IS NOT NULL AND closed_at>=completed_at AND closed_by=admin_id)
            OR private.service_quotation_net_paid(quote_id) IS DISTINCT FROM 100
            OR (SELECT count(*) FROM public.audit_logs WHERE action='SERVICE_DELIVERY_TRANSITION'
                AND entity_id=request_id AND details->>'method'='automatic_settlement') <> 1
        THEN RAISE EXCEPTION 'Automatic closure did not reconcile both requirements'; END IF;

        -- The existing independent verification guard also applies when finance
        -- staff have both record and verify permissions.
        PERFORM set_config('request.jwt.claim.sub', finance_id::text, true);
        pay := public.record_service_payment(gen_random_uuid(),customer_id,department,1,'cash',tag||'-delegated',current_date,NULL);
        BEGIN
            PERFORM public.verify_service_payment(pay,(SELECT updated_at FROM public.service_payments WHERE id=pay),
                'verified','Synthetic self-verification');
            RAISE EXCEPTION 'Delegated self-verification unexpectedly succeeded';
        EXCEPTION WHEN insufficient_privilege THEN NULL;
        END;
        PERFORM set_config('request.jwt.claim.sub', admin_id::text, true);
        PERFORM public.verify_service_payment(pay,(SELECT updated_at FROM public.service_payments WHERE id=pay),
            'verified','Synthetic independent confirmation');
    END LOOP;
    SET CONSTRAINTS ALL IMMEDIATE;
END;
$test$;
ROLLBACK;
SELECT 'PASS: both departments, atomic quotation and payment, revision, retry, independent verification, and both automatic closure orders' AS result;
