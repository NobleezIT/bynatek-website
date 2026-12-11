BEGIN;
SET LOCAL lock_timeout = '5s';

DO $integrated$
DECLARE
    actor uuid;
    customer uuid;
    canonical_reference text;
    reg_result jsonb;
    public_attempt jsonb;
    conflict_result jsonb;
    tag text := gen_random_uuid()::text;
    name text := 'Integrated workflow QA ' || tag;
    fixture_email text := tag || '@example.invalid';
    version timestamptz;
    category uuid;
    course uuid;
    cohort uuid;
    participant uuid;
    registration uuid;
    academy_payment uuid;
    academy_enrolment uuid;
    dept text;
    service uuid;
    request uuid;
    quote uuid;
    payment uuid;
    previous_quote uuid;
    requests uuid[] := ARRAY[]::uuid[];
    payment_key uuid;
BEGIN
    SELECT s.id INTO STRICT actor FROM public.staff_profiles s
    JOIN public.staff_roles sr ON sr.staff_id=s.id JOIN public.roles ro ON ro.id=sr.role_id
    WHERE s.is_active AND ro.slug='super_admin' LIMIT 1;
    PERFORM set_config('request.jwt.claim.sub',actor::text,true);

    reg_result := public.resolve_staff_customer_registration(gen_random_uuid(),'individual',name,'manual','academy',p_email=>fixture_email);
    SELECT r.customer_id INTO STRICT customer FROM public.customer_registration_requests r WHERE r.id=(reg_result->>'request_id')::uuid;
    SELECT c.customer_reference INTO STRICT canonical_reference FROM public.customers c WHERE c.id=customer;
    IF customer IS NULL OR reg_result->>'status' IS DISTINCT FROM 'approved' THEN
        RAISE EXCEPTION 'Customer intake failed';
    END IF;

    public_attempt := public.resolve_staff_customer_registration(gen_random_uuid(),'individual',name,'contact_form','academy',
        p_email=>fixture_email,p_customer_reference=>canonical_reference);
    conflict_result := public.resolve_staff_customer_registration(gen_random_uuid(),'individual',name,'manual','professional_services',
        p_email=>fixture_email,p_customer_reference=>canonical_reference);
    IF public_attempt->>'status' IS DISTINCT FROM 'pending' OR conflict_result->>'status' IS DISTINCT FROM 'pending'
        OR EXISTS (SELECT 1 FROM public.customer_registration_requests r WHERE r.id IN
            ((public_attempt->>'request_id')::uuid,(conflict_result->>'request_id')::uuid) AND r.customer_id IS NOT NULL)
    THEN RAISE EXCEPTION 'Untrusted or cross-department intake was linked'; END IF;

    PERFORM public.assign_customer_department(customer,'professional_services');
    PERFORM public.assign_customer_department(customer,'it_solutions');
    reg_result := public.resolve_staff_customer_registration(gen_random_uuid(),'individual',name,'manual','it_solutions',
        p_email=>fixture_email,p_customer_reference=>canonical_reference);
    IF reg_result->>'status' IS DISTINCT FROM 'approved' OR NOT EXISTS(
        SELECT 1 FROM public.customer_registration_requests r WHERE r.id=(reg_result->>'request_id')::uuid AND r.customer_id=customer
    ) THEN RAISE EXCEPTION 'Explicit same-department reuse did not preserve the customer'; END IF;

    category := public.create_academy_category('QA '||tag,'qa-'||tag,NULL,0);
    course := public.create_academy_course(category,'Integrated Academy QA','qa-'||tag,'Test','Test',
        ARRAY[]::text[],'[]',NULL,'beginner',10,0);
    cohort := public.create_academy_cohort(course,'QA-'||upper(tag),'Integrated cohort','online','private',
        current_date+10,current_date+20,now()-interval '1 day',now()+interval '5 days',NULL,NULL,1,100,false,100,NULL,24);
    PERFORM public.set_academy_cohort_status(cohort,(SELECT updated_at FROM public.course_cohorts WHERE id=cohort),'scheduled',NULL);
    PERFORM public.set_academy_cohort_status(cohort,(SELECT updated_at FROM public.course_cohorts WHERE id=cohort),'registration_open',NULL);
    participant := public.create_academy_participant(customer,customer,'individual',NULL,'adult',NULL);
    registration := public.create_academy_registration(cohort,'individual',name,NULL,fixture_email,NULL,NULL,'adult',NULL,
        'test-v1',now(),NULL,NULL,NULL,'manual',NULL,NULL);
    PERFORM public.link_academy_registration_customer(registration,(SELECT updated_at FROM public.course_registrations WHERE id=registration),customer,NULL);
    PERFORM public.link_academy_registration_participant(registration,(SELECT updated_at FROM public.course_registrations WHERE id=registration),participant);
    PERFORM public.transition_academy_registration(registration,(SELECT updated_at FROM public.course_registrations WHERE id=registration),'under_review',NULL);
    PERFORM public.transition_academy_registration(registration,(SELECT updated_at FROM public.course_registrations WHERE id=registration),'approved','Synthetic identity');
    academy_payment := public.record_academy_payment(gen_random_uuid(),customer,100,'cash','academy-'||tag,current_date,'Synthetic receipt');
    PERFORM public.confirm_and_allocate_academy_payment(gen_random_uuid(),academy_payment,
        (SELECT updated_at FROM public.academy_payments WHERE id=academy_payment),registration,100,'Synthetic confirmation');
    SELECT e.id INTO STRICT academy_enrolment FROM public.course_enrollments e WHERE e.registration_id=registration AND e.status='confirmed' AND e.customer_id=customer;

    FOREACH dept IN ARRAY ARRAY['professional_services','it_solutions'] LOOP
        category := public.create_service_category(dept,'QA '||tag,'qa-'||tag,NULL,0);
        service := public.create_service_catalog_entry(dept,category,'QA '||tag,'qa-'||tag,'Synthetic service',0,
            ARRAY[]::text[],CASE dept WHEN 'it_solutions' THEN 'computer-support' ELSE 'data-analytics' END,ARRAY['remote','onsite']);
        PERFORM public.set_service_catalog_status(service,(SELECT updated_at FROM public.service_catalog WHERE id=service),'published');
        request := public.create_service_request(dept,service,'individual',name,NULL,fixture_email,NULL,'Synthetic request','{}',
            'remote',NULL,NULL,NULL,NULL,'test-v1',now());
        requests := array_append(requests, request);
        PERFORM public.review_service_request(request,(SELECT updated_at FROM public.service_requests WHERE id=request),'under_review',NULL);
        PERFORM public.link_service_request_customer(request,(SELECT updated_at FROM public.service_requests WHERE id=request),customer);
        PERFORM public.review_service_request(request,(SELECT updated_at FROM public.service_requests WHERE id=request),'quotation_pending',NULL);
        quote := public.prepare_and_issue_service_quotation(request,(SELECT updated_at FROM public.service_requests WHERE id=request),
            NULL,NULL,'Synthetic scope','One week','Synthetic terms','After delivery',clock_timestamp()+interval '7 days',
            '[{"description":"Synthetic work","quantity":1,"unit_price":100}]',0,0,0);
        PERFORM public.resolve_service_quotation(quote,(SELECT updated_at FROM public.quotations WHERE id=quote),
            'accepted',NULL,'email','Synthetic acceptance');
        PERFORM public.transition_service_delivery(request,(SELECT updated_at FROM public.service_requests WHERE id=request),'in_progress',NULL);
        payment := public.record_service_payment(gen_random_uuid(),customer,dept,100,'cash',dept||'-'||tag,current_date,'Synthetic receipt');
        SELECT updated_at INTO version FROM public.service_payments WHERE id=payment;
        payment_key := gen_random_uuid();

        IF dept='it_solutions' THEN
            BEGIN
                PERFORM public.confirm_and_allocate_service_payment(payment,version,payment_key,previous_quote,100,'Wrong department test');
                SET CONSTRAINTS ALL IMMEDIATE;
                RAISE EXCEPTION 'Cross-department allocation unexpectedly succeeded';
            EXCEPTION WHEN check_violation THEN NULL;
            END;
            IF NOT EXISTS (SELECT 1 FROM public.service_payments p WHERE p.id=payment AND p.verification_status='pending_verification')
                OR EXISTS (SELECT 1 FROM public.service_payment_allocations a WHERE a.payment_id=payment)
            THEN RAISE EXCEPTION 'Cross-department failure left partial financial state'; END IF;
            PERFORM public.confirm_and_allocate_service_payment(payment,version,payment_key,quote,100,'Synthetic confirmation');
            IF NOT EXISTS (SELECT 1 FROM public.service_requests r WHERE r.id=request AND r.status='in_progress')
            THEN RAISE EXCEPTION 'Fully paid but incomplete IT request closed'; END IF;
            PERFORM public.transition_service_delivery(request,(SELECT updated_at FROM public.service_requests WHERE id=request),'completed','Synthetic delivery');
        ELSE
            previous_quote := quote;
            PERFORM public.transition_service_delivery(request,(SELECT updated_at FROM public.service_requests WHERE id=request),'completed','Synthetic delivery');
            IF NOT EXISTS (SELECT 1 FROM public.service_requests r WHERE r.id=request AND r.status='completed' AND r.closed_at IS NULL)
            THEN RAISE EXCEPTION 'Unsettled Professional Services request closed'; END IF;
            PERFORM public.confirm_and_allocate_service_payment(payment,version,payment_key,quote,100,'Synthetic confirmation');
        END IF;

        IF NOT EXISTS (SELECT 1 FROM public.service_requests r
            WHERE r.id=request AND r.customer_id=customer AND r.status='closed' AND r.closed_at>=r.completed_at)
            OR private.service_quotation_net_paid(quote) IS DISTINCT FROM 100
        THEN RAISE EXCEPTION 'Service did not close with the correct customer and settlement'; END IF;
    END LOOP;

    IF (SELECT count(*) FROM public.customers c WHERE c.email=fixture_email)<>1
        OR (SELECT count(*) FROM public.customer_departments d WHERE d.customer_id=customer AND d.is_active)<>3
        OR private.academy_enrollment_net_paid(academy_enrolment) IS DISTINCT FROM 100
        OR (SELECT count(*) FROM public.audit_logs a WHERE a.entity_id=academy_enrolment
               AND a.action='ACADEMY_ENROLLMENT_CONFIRMED' AND a.details->>'method'='automatic_eligibility')<>1
        OR (SELECT count(*) FROM public.audit_logs a WHERE a.entity_id=ANY(requests)
               AND a.action='SERVICE_DELIVERY_TRANSITION' AND a.details->>'method'='automatic_settlement')<>2
    THEN RAISE EXCEPTION 'Integrated identity, ledger or audit reconciliation failed'; END IF;
    SET CONSTRAINTS ALL IMMEDIATE;
END;
$integrated$;

ROLLBACK;
SELECT 'PASS: one canonical customer, untrusted intake held, Academy confirmed, both Services departments issued and accepted, ledgers isolated, both closure orders audited' AS result;
