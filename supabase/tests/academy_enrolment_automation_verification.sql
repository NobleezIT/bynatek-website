BEGIN;
SET LOCAL lock_timeout = '5s';
DO $test$
DECLARE
    admin_id uuid;
    finance_id uuid;
    customer_id uuid;
    participant_id uuid;
    category_id uuid;
    course_id uuid;
    cohort_id uuid;
    free_cohort_id uuid;
    paid_registration uuid;
    free_registration_id uuid;
    paid_enrollment uuid;
    payment_id uuid;
    allocation_id uuid;
    second_payment uuid;
    delegated_payment uuid;
    submission_id uuid := gen_random_uuid();
    version timestamptz;
    tag text := gen_random_uuid()::text;
BEGIN
    SELECT s.id INTO STRICT admin_id
    FROM public.staff_profiles s JOIN public.staff_roles sr ON sr.staff_id=s.id
    JOIN public.roles r ON r.id=sr.role_id WHERE s.is_active AND r.slug='super_admin' LIMIT 1;
    SELECT s.id INTO STRICT finance_id
    FROM public.staff_profiles s JOIN public.staff_roles sr ON sr.staff_id=s.id
    JOIN public.roles r ON r.id=sr.role_id
    WHERE s.is_active AND r.slug='finance_officer' AND s.id<>admin_id
        AND NOT EXISTS (
            SELECT 1 FROM public.staff_roles sr2 JOIN public.roles r2 ON r2.id=sr2.role_id
            WHERE sr2.staff_id=s.id AND r2.slug='super_admin'
        )
    LIMIT 1;

    PERFORM set_config('request.jwt.claim.sub', admin_id::text, true);
    customer_id := public.create_customer('individual', 'Automation QA '||tag, 'manual', p_email=>tag||'@example.invalid');
    PERFORM public.assign_customer_department(customer_id,'academy');
    participant_id := public.create_academy_participant(customer_id,customer_id,'individual',NULL,'adult',NULL);
    category_id := public.create_academy_category('Test '||tag,'test-'||tag,NULL,0);
    course_id := public.create_academy_course(category_id,'Automation QA','test-'||tag,'Test','Test',ARRAY[]::text[],'[]'::jsonb,NULL,'beginner',10,0);
    cohort_id := public.create_academy_cohort(course_id,'TEST-'||upper(tag),'Paid cohort','online','private',
        current_date+10,current_date+20,now()-interval '1 day',now()+interval '5 days',
        NULL,NULL,1,100,false,100,NULL,24);
    free_cohort_id := public.create_academy_cohort(course_id,'FREE-'||upper(tag),'Free cohort','online','private',
        current_date+10,current_date+20,now()-interval '1 day',now()+interval '5 days',
        NULL,NULL,1,0,false,0,NULL,24);

    FOR pass IN 1..2 LOOP
        IF pass=2 THEN cohort_id:=free_cohort_id; END IF;
        SELECT updated_at INTO version FROM public.course_cohorts WHERE id=cohort_id;
        PERFORM public.set_academy_cohort_status(cohort_id,version,'scheduled',NULL);
        SELECT updated_at INTO version FROM public.course_cohorts WHERE id=cohort_id;
        PERFORM public.set_academy_cohort_status(cohort_id,version,'registration_open',NULL);
        free_registration_id := public.create_academy_registration(cohort_id,'individual','Synthetic adult',
            NULL,tag||'@example.invalid',NULL,NULL,'adult',NULL,'test-v1',now(),NULL,NULL,NULL,'manual',NULL,NULL);
        SELECT updated_at INTO version FROM public.course_registrations WHERE id=free_registration_id;
        PERFORM public.link_academy_registration_customer(free_registration_id,version,customer_id,NULL);
        SELECT updated_at INTO version FROM public.course_registrations WHERE id=free_registration_id;
        PERFORM public.link_academy_registration_participant(free_registration_id,version,participant_id);
        SELECT updated_at INTO version FROM public.course_registrations WHERE id=free_registration_id;
        PERFORM public.transition_academy_registration(free_registration_id,version,'under_review',NULL);
        SELECT updated_at INTO version FROM public.course_registrations WHERE id=free_registration_id;
        PERFORM public.transition_academy_registration(free_registration_id,version,'approved','Synthetic approval');
        IF pass=1 THEN paid_registration:=free_registration_id; END IF;
    END LOOP;

    IF NOT EXISTS (SELECT 1 FROM public.course_enrollments
        WHERE registration_id=free_registration_id AND status='confirmed' AND agreed_fee=0)
    THEN RAISE EXCEPTION 'Free registration did not automatically confirm'; END IF;

    payment_id := public.record_academy_payment(gen_random_uuid(),customer_id,40,'cash',NULL,current_date,NULL);
    SELECT updated_at INTO version FROM public.academy_payments WHERE id=payment_id;
    BEGIN
        PERFORM public.confirm_and_allocate_academy_payment(submission_id,payment_id,version,paid_registration,41,'Synthetic receipt');
        RAISE EXCEPTION 'Excess allocation unexpectedly succeeded';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
    IF NOT EXISTS (SELECT 1 FROM public.academy_payments WHERE id=payment_id AND verification_status='pending_verification')
        OR EXISTS (SELECT 1 FROM public.course_enrollments WHERE registration_id=paid_registration)
    THEN RAISE EXCEPTION 'Verification or enrolment survived an invalid allocation'; END IF;

    allocation_id := public.confirm_and_allocate_academy_payment(submission_id,payment_id,version,paid_registration,40,'Synthetic receipt');
    IF allocation_id IS DISTINCT FROM public.confirm_and_allocate_academy_payment(
        submission_id,payment_id,version,paid_registration,40,'Synthetic receipt')
    THEN RAISE EXCEPTION 'Combined payment replay was not idempotent'; END IF;
    SELECT id INTO STRICT paid_enrollment FROM public.course_enrollments WHERE registration_id=paid_registration;
    IF NOT EXISTS (SELECT 1 FROM public.course_enrollments WHERE id=paid_enrollment AND status='pending_confirmation')
    THEN RAISE EXCEPTION 'Part payment confirmed a full-payment enrolment'; END IF;

    second_payment := public.record_academy_payment(gen_random_uuid(),customer_id,60,'cash',NULL,current_date,NULL);
    PERFORM set_config('request.jwt.claim.sub',finance_id::text,true);
    delegated_payment := public.record_academy_payment(gen_random_uuid(),customer_id,1,'cash',NULL,current_date,NULL);
    SELECT updated_at INTO version FROM public.academy_payments WHERE id=delegated_payment;
    BEGIN
        PERFORM public.verify_academy_payment(delegated_payment,version,'verified','Synthetic delegated self-verification');
        RAISE EXCEPTION 'Delegated self-verification unexpectedly succeeded';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
    SELECT updated_at INTO version FROM public.academy_payments WHERE id=second_payment;
    BEGIN
        PERFORM public.confirm_and_allocate_academy_payment(gen_random_uuid(),second_payment,version,paid_registration,60,'Synthetic delegated combined action');
        RAISE EXCEPTION 'Delegated combined action unexpectedly succeeded';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
    PERFORM public.verify_academy_payment(second_payment,version,'verified','Synthetic independent verification');
    PERFORM public.allocate_academy_payment(gen_random_uuid(),second_payment,paid_enrollment,60,NULL);
    IF NOT EXISTS (SELECT 1 FROM public.course_enrollments WHERE id=paid_enrollment AND status='confirmed' AND confirmed_by=finance_id)
        OR (SELECT count(*) FROM public.audit_logs WHERE entity_id=paid_enrollment AND action='ACADEMY_ENROLLMENT_CONFIRMED'
            AND actor_id=finance_id AND details->>'method'='automatic_eligibility') <> 1
    THEN RAISE EXCEPTION 'Eligible allocated enrolment did not confirm exactly once'; END IF;
    -- The first enrolment occupies the last seat in the paid cohort.
    -- A second valid payment is retained without overbooking it.
    PERFORM set_config('request.jwt.claim.sub', admin_id::text, true);
    SELECT e.cohort_id INTO cohort_id FROM public.course_enrollments e WHERE e.id=paid_enrollment;
    customer_id := public.create_customer('individual','Capacity QA '||tag,'manual',
        p_email=>'capacity-'||tag||'@example.invalid');
    PERFORM public.assign_customer_department(customer_id,'academy');
    participant_id := public.create_academy_participant(customer_id,customer_id,'individual',NULL,'adult',NULL);
    paid_registration := public.create_academy_registration(cohort_id,'individual','Capacity fixture',
        NULL,'capacity-'||tag||'@example.invalid',NULL,NULL,'adult',NULL,'test-v1',now(),NULL,NULL,NULL,'manual',NULL,NULL);
    SELECT updated_at INTO version FROM public.course_registrations WHERE id=paid_registration;
    PERFORM public.link_academy_registration_customer(paid_registration,version,customer_id,NULL);
    SELECT updated_at INTO version FROM public.course_registrations WHERE id=paid_registration;
    PERFORM public.link_academy_registration_participant(paid_registration,version,participant_id);
    SELECT updated_at INTO version FROM public.course_registrations WHERE id=paid_registration;
    PERFORM public.transition_academy_registration(paid_registration,version,'under_review',NULL);
    SELECT updated_at INTO version FROM public.course_registrations WHERE id=paid_registration;
    PERFORM public.transition_academy_registration(paid_registration,version,'approved','Synthetic capacity fixture');
    payment_id := public.record_academy_payment(gen_random_uuid(),customer_id,100,'cash',NULL,current_date,NULL);
    SELECT updated_at INTO version FROM public.academy_payments WHERE id=payment_id;
    allocation_id := public.confirm_and_allocate_academy_payment(
        gen_random_uuid(),payment_id,version,paid_registration,100,'Synthetic capacity receipt');
    IF NOT EXISTS (
        SELECT 1 FROM public.course_enrollments e JOIN public.academy_payment_allocations a ON a.enrollment_id=e.id
        WHERE a.id=allocation_id AND e.registration_id=paid_registration AND e.status='pending_confirmation'
    ) OR (SELECT count(*) FROM public.course_enrollments e WHERE e.cohort_id=
        (SELECT c.cohort_id FROM public.course_registrations c WHERE c.id=paid_registration)
        AND e.status='confirmed') <> 1
    THEN RAISE EXCEPTION 'A full cohort either overbooked or did not retain the valid allocation'; END IF;

    SET CONSTRAINTS ALL IMMEDIATE;
END;
$test$;
ROLLBACK;
SELECT 'PASS: free and paid enrolment, atomic rollback, replay, independent verification, automatic confirmation, and cohort capacity' AS result;
