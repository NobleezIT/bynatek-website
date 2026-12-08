BEGIN;
CREATE FUNCTION public.submit_public_academy_registration(p_submission_id uuid,p_cohort_id uuid,p_type text,p_name text,p_email text,p_phone text,p_participant text,p_age text,p_relationship text,p_privacy boolean,p_consent boolean,p_email_digest text,p_phone_digest text) RETURNS text
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid := gen_random_uuid(); v_now timestamptz := clock_timestamp(); v_existing public.course_registrations%ROWTYPE;
BEGIN
 IF session_user <> 'bynatek_enquiry_gateway' THEN RAISE EXCEPTION 'Denied' USING ERRCODE='42501'; END IF;
 IF p_submission_id IS NULL OR p_cohort_id IS NULL OR p_privacy IS DISTINCT FROM true OR p_type IS NULL OR p_type NOT IN ('individual','guardian_assisted') OR p_name IS NULL OR (p_email IS NULL AND p_phone IS NULL) OR (p_email IS NOT NULL) <> (p_email_digest IS NOT NULL) OR (p_phone IS NOT NULL) <> (p_phone_digest IS NOT NULL) OR (p_email_digest IS NOT NULL AND p_email_digest !~ '^[0-9a-f]{64}$') OR (p_phone_digest IS NOT NULL AND p_phone_digest !~ '^[0-9a-f]{64}$') THEN RAISE EXCEPTION 'Invalid input' USING ERRCODE='22023'; END IF;
 IF p_type='guardian_assisted' AND (p_consent IS DISTINCT FROM true OR p_age IS NULL OR p_age NOT IN ('under_13','13_to_17') OR p_participant IS NULL OR p_relationship IS NULL) THEN RAISE EXCEPTION 'Invalid consent' USING ERRCODE='22023'; END IF;
 IF p_type='individual' AND (p_age IS DISTINCT FROM 'adult' OR p_participant IS NOT NULL OR p_relationship IS NOT NULL OR p_consent IS DISTINCT FROM false) THEN RAISE EXCEPTION 'Invalid individual registration' USING ERRCODE='22023'; END IF;
 PERFORM pg_catalog.pg_advisory_xact_lock(20261201,71);
 PERFORM private.lock_academy_integrity();
 SELECT * INTO v_existing FROM public.course_registrations WHERE submission_id=p_submission_id;
 IF FOUND THEN
  IF v_existing.source='public_form' AND ROW(v_existing.cohort_id,v_existing.registration_type,v_existing.submitted_full_name,v_existing.submitted_email,v_existing.submitted_phone,v_existing.submitted_participant_name,v_existing.submitted_age_group,v_existing.submitted_guardian_relationship) IS NOT DISTINCT FROM ROW(p_cohort_id,p_type,p_name,p_email,p_phone,p_participant,p_age,p_relationship) THEN RETURN 'accepted'; END IF;
  RETURN 'conflict';
 END IF;
 IF NOT EXISTS (SELECT 1 FROM public.course_cohorts h JOIN public.courses c ON c.id=h.course_id JOIN public.course_categories k ON k.id=c.category_id WHERE h.id=p_cohort_id AND k.is_active AND c.status='published' AND h.audience_type='public' AND h.status='registration_open' AND h.registration_opens_at<=clock_timestamp() AND h.registration_closes_at>clock_timestamp() AND private.academy_occupied_seats(h.id,clock_timestamp())<h.capacity) THEN RETURN 'unavailable'; END IF;
 IF EXISTS (SELECT 1 FROM private.enquiry_rate_events WHERE kind='contact' AND digest IN (p_email_digest,p_phone_digest) AND created_at>=clock_timestamp()-interval '1 hour' GROUP BY digest HAVING count(*)>=3) THEN RETURN 'limited'; END IF;
 INSERT INTO public.course_registrations(id,registration_reference,submission_id,cohort_id,registration_type,submitted_full_name,submitted_email,submitted_phone,submitted_participant_name,submitted_age_group,submitted_guardian_relationship,privacy_notice_version,privacy_acknowledged_at,guardian_consent_version,guardian_consent_at,consent_given_by_name,source)
 VALUES(v_id,'REG-'||upper(replace(v_id::text,'-','')),p_submission_id,p_cohort_id,p_type,p_name,p_email,p_phone,p_participant,p_age,p_relationship,'development-2026-12-07',v_now,CASE WHEN p_consent THEN 'development-2026-12-07' END,CASE WHEN p_consent THEN v_now END,CASE WHEN p_consent THEN p_name END,'public_form');
 INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details) VALUES(NULL,'ACADEMY_REGISTRATION_CREATED','course_registration',v_id,jsonb_build_object('source','public_form'));
 INSERT INTO private.enquiry_rate_events(kind,digest) SELECT 'contact',d FROM (SELECT DISTINCT unnest(ARRAY[p_email_digest,p_phone_digest]) AS d) x WHERE d IS NOT NULL;
 RETURN 'accepted';
END; $$;
REVOKE ALL ON FUNCTION public.submit_public_academy_registration(uuid,uuid,text,text,text,text,text,text,text,boolean,boolean,text,text) FROM PUBLIC,anon,authenticated,service_role,bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.submit_public_academy_registration(uuid,uuid,text,text,text,text,text,text,text,boolean,boolean,text,text) TO bynatek_enquiry_gateway;
COMMIT;
