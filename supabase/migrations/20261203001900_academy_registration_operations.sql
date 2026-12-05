BEGIN;
CREATE FUNCTION public.create_academy_registration(p_cohort_id uuid,p_registration_type text,p_full_name text,p_organisation_name text,p_email text,p_phone text,p_participant_name text,p_age_group text,p_guardian_relationship text,p_privacy_version text,p_privacy_at timestamptz,p_consent_version text,p_consent_at timestamptz,p_consent_name text,p_source text,p_group_id uuid,p_submission_id uuid) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid := gen_random_uuid();
BEGIN
 PERFORM private.require_academy_permission('academy.registrations.create');
 PERFORM private.lock_academy_integrity();
 IF p_source IS NULL OR p_source='public_form' THEN RAISE EXCEPTION 'Staff registration source required.' USING ERRCODE='22023'; END IF;
 IF NOT EXISTS (SELECT 1 FROM public.course_cohorts WHERE id=p_cohort_id AND status IN ('scheduled','registration_open','registration_closed')) THEN RAISE EXCEPTION 'Cohort unavailable for registration.' USING ERRCODE='23514'; END IF;
 INSERT INTO public.course_registrations(id,registration_reference,submission_id,group_registration_id,cohort_id,registration_type,submitted_full_name,submitted_organisation_name,submitted_email,submitted_phone,submitted_participant_name,submitted_age_group,submitted_guardian_relationship,privacy_notice_version,privacy_acknowledged_at,guardian_consent_version,guardian_consent_at,consent_given_by_name,source,created_by)
 VALUES(v_id,'REG-'||upper(replace(v_id::text,'-','')),coalesce(p_submission_id,gen_random_uuid()),p_group_id,p_cohort_id,p_registration_type,btrim(p_full_name),nullif(btrim(p_organisation_name),''),nullif(lower(btrim(p_email)),''),nullif(btrim(p_phone),''),nullif(btrim(p_participant_name),''),p_age_group,nullif(btrim(p_guardian_relationship),''),btrim(p_privacy_version),p_privacy_at,nullif(btrim(p_consent_version),''),p_consent_at,nullif(btrim(p_consent_name),''),p_source,auth.uid());
 PERFORM private.write_academy_audit_log('ACADEMY_REGISTRATION_CREATED','course_registration',v_id);
 RETURN v_id;
END;
$$;
REVOKE ALL ON FUNCTION public.create_academy_registration(uuid,text,text,text,text,text,text,text,text,text,timestamptz,text,timestamptz,text,text,uuid,uuid) FROM PUBLIC,anon,authenticated,service_role,bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.create_academy_registration(uuid,text,text,text,text,text,text,text,text,text,timestamptz,text,timestamptz,text,text,uuid,uuid) TO authenticated;
CREATE FUNCTION public.link_academy_registration_customer(p_id uuid,p_expected_updated_at timestamptz,p_customer_id uuid,p_request_id uuid) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_old public.course_registrations%ROWTYPE;
BEGIN
 PERFORM private.require_academy_permission('academy.registrations.review');
 PERFORM private.lock_academy_integrity();
 SELECT * INTO v_old FROM public.course_registrations WHERE id=p_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Registration not found.' USING ERRCODE='P0002'; END IF;
 IF p_expected_updated_at IS NULL OR v_old.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Record changed; reload.' USING ERRCODE='40001'; END IF;
 IF v_old.status NOT IN ('pending','under_review') OR (p_customer_id IS NULL AND p_request_id IS NULL) THEN RAISE EXCEPTION 'Invalid customer linkage.' USING ERRCODE='23514'; END IF;
 IF p_customer_id IS NOT NULL THEN PERFORM private.require_academy_customer(p_customer_id); END IF;
 UPDATE public.course_registrations SET customer_id=p_customer_id,customer_registration_request_id=p_request_id WHERE id=p_id;
 PERFORM private.write_academy_audit_log('ACADEMY_REGISTRATION_CUSTOMER_LINKED','course_registration',p_id);
 RETURN p_id;
END;
$$;
REVOKE ALL ON FUNCTION public.link_academy_registration_customer(uuid,timestamptz,uuid,uuid) FROM PUBLIC,anon,authenticated,service_role,bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.link_academy_registration_customer(uuid,timestamptz,uuid,uuid) TO authenticated;
CREATE FUNCTION public.link_academy_registration_participant(p_id uuid,p_expected_updated_at timestamptz,p_participant_id uuid) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_old public.course_registrations%ROWTYPE;
BEGIN
 PERFORM private.require_academy_permission('academy.registrations.review');
 PERFORM private.lock_academy_integrity();
 SELECT * INTO v_old FROM public.course_registrations WHERE id=p_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Registration not found.' USING ERRCODE='P0002'; END IF;
 IF p_expected_updated_at IS NULL OR v_old.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Record changed; reload.' USING ERRCODE='40001'; END IF;
 IF v_old.status NOT IN ('pending','under_review') OR NOT EXISTS(SELECT 1 FROM public.academy_participants WHERE id=p_participant_id AND is_active AND customer_id=v_old.customer_id AND participant_type=v_old.registration_type AND age_group=v_old.submitted_age_group) THEN RAISE EXCEPTION 'Invalid participant linkage.' USING ERRCODE='23514'; END IF;
 PERFORM private.require_academy_customer(v_old.customer_id);
 UPDATE public.course_registrations SET participant_id=p_participant_id WHERE id=p_id;
 PERFORM private.write_academy_audit_log('ACADEMY_REGISTRATION_PARTICIPANT_LINKED','course_registration',p_id);
 RETURN p_id;
END;
$$;
REVOKE ALL ON FUNCTION public.link_academy_registration_participant(uuid,timestamptz,uuid) FROM PUBLIC,anon,authenticated,service_role,bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.link_academy_registration_participant(uuid,timestamptz,uuid) TO authenticated;
CREATE FUNCTION public.transition_academy_registration(p_id uuid,p_expected_updated_at timestamptz,p_status text,p_notes text) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_old public.course_registrations%ROWTYPE;
BEGIN
 PERFORM private.require_academy_permission('academy.registrations.review');
 PERFORM private.lock_academy_integrity();
 SELECT * INTO v_old FROM public.course_registrations WHERE id=p_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Registration not found.' USING ERRCODE='P0002'; END IF;
 IF p_expected_updated_at IS NULL OR v_old.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Record changed; reload.' USING ERRCODE='40001'; END IF;
 IF NOT coalesce((v_old.status='pending' AND p_status IN ('under_review','cancelled')) OR (v_old.status='under_review' AND p_status IN ('approved','rejected','cancelled')),false) THEN RAISE EXCEPTION 'Invalid registration transition.' USING ERRCODE='23514'; END IF;
 IF p_status IN ('approved','rejected','cancelled') AND nullif(btrim(p_notes),'') IS NULL THEN RAISE EXCEPTION 'Decision reason required.' USING ERRCODE='22023'; END IF;
 UPDATE public.course_registrations SET status=p_status,
 reviewed_by=CASE WHEN p_status='cancelled' THEN v_old.reviewed_by ELSE auth.uid() END,
 reviewed_at=CASE WHEN p_status='cancelled' THEN v_old.reviewed_at ELSE clock_timestamp() END,
 review_notes=CASE WHEN p_status='cancelled' THEN v_old.review_notes ELSE nullif(btrim(p_notes),'') END,
 cancelled_by=CASE WHEN p_status='cancelled' THEN auth.uid() END,
 cancelled_at=CASE WHEN p_status='cancelled' THEN clock_timestamp() END,
 cancellation_reason=CASE WHEN p_status='cancelled' THEN btrim(p_notes) END WHERE id=p_id;
 PERFORM private.write_academy_audit_log(CASE p_status WHEN 'under_review' THEN 'ACADEMY_REGISTRATION_REVIEW_STARTED' ELSE 'ACADEMY_REGISTRATION_'||upper(p_status) END,'course_registration',p_id);
 RETURN p_id;
END;
$$;
REVOKE ALL ON FUNCTION public.transition_academy_registration(uuid,timestamptz,text,text) FROM PUBLIC,anon,authenticated,service_role,bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.transition_academy_registration(uuid,timestamptz,text,text) TO authenticated;
COMMIT;
