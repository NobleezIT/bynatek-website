BEGIN;
CREATE FUNCTION public.create_academy_participant(p_customer_id uuid,p_individual_customer_id uuid,p_participant_type text,p_participant_name text,p_age_group text,p_guardian_relationship text) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid := gen_random_uuid();
BEGIN
 PERFORM private.require_academy_permission('academy.enrollments.manage');
 PERFORM private.lock_academy_integrity();
 INSERT INTO public.academy_participants(id,participant_reference,customer_id,individual_customer_id,participant_type,participant_name,age_group,guardian_relationship,created_by)
 VALUES(v_id,'PART-'||upper(replace(v_id::text,'-','')),p_customer_id,p_individual_customer_id,p_participant_type,nullif(btrim(p_participant_name),''),p_age_group,nullif(btrim(p_guardian_relationship),''),auth.uid());
 PERFORM private.write_academy_audit_log('ACADEMY_PARTICIPANT_CREATED','academy_participant',v_id);
 RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.create_academy_participant(uuid,uuid,text,text,text,text) FROM PUBLIC,anon,authenticated,service_role,bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.create_academy_participant(uuid,uuid,text,text,text,text) TO authenticated;

CREATE FUNCTION public.update_academy_participant(p_id uuid,p_expected_updated_at timestamptz,p_participant_name text,p_age_group text,p_guardian_relationship text) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_old public.academy_participants%ROWTYPE;
BEGIN
 PERFORM private.require_academy_permission('academy.enrollments.manage');
 PERFORM private.lock_academy_integrity();
 SELECT * INTO v_old FROM public.academy_participants WHERE id=p_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Participant not found.' USING ERRCODE='P0002'; END IF;
 IF p_expected_updated_at IS NULL OR v_old.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Record changed; reload before retrying.' USING ERRCODE='40001'; END IF;
 IF NOT v_old.is_active THEN RAISE EXCEPTION 'Reactivate participant before editing.' USING ERRCODE='23514'; END IF;
 IF p_age_group IS DISTINCT FROM v_old.age_group AND EXISTS(SELECT 1 FROM public.course_registrations WHERE participant_id=p_id AND status IN ('pending','under_review','approved')) THEN RAISE EXCEPTION 'Age group change requires controlled reconciliation.' USING ERRCODE='23514'; END IF;
 UPDATE public.academy_participants SET participant_name=nullif(btrim(p_participant_name),''),age_group=p_age_group,guardian_relationship=nullif(btrim(p_guardian_relationship),'') WHERE id=p_id;
 PERFORM private.write_academy_audit_log('ACADEMY_PARTICIPANT_UPDATED','academy_participant',p_id);
 RETURN p_id;
END; $$;
REVOKE ALL ON FUNCTION public.update_academy_participant(uuid,timestamptz,text,text,text) FROM PUBLIC,anon,authenticated,service_role,bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.update_academy_participant(uuid,timestamptz,text,text,text) TO authenticated;

CREATE FUNCTION public.set_academy_participant_active(p_id uuid,p_expected_updated_at timestamptz,p_is_active boolean,p_reason text) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_old public.academy_participants%ROWTYPE;
BEGIN
 PERFORM private.require_academy_permission('academy.enrollments.manage');
 PERFORM private.lock_academy_integrity();
 SELECT * INTO v_old FROM public.academy_participants WHERE id=p_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Participant not found.' USING ERRCODE='P0002'; END IF;
 IF p_expected_updated_at IS NULL OR v_old.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Record changed; reload before retrying.' USING ERRCODE='40001'; END IF;
 IF p_is_active IS NULL OR p_is_active=v_old.is_active THEN RAISE EXCEPTION 'Invalid participant transition.' USING ERRCODE='23514'; END IF;
 IF NOT p_is_active THEN
  IF nullif(btrim(p_reason),'') IS NULL THEN RAISE EXCEPTION 'Deactivation reason required.' USING ERRCODE='22023'; END IF;
  IF EXISTS(SELECT 1 FROM public.course_registrations r WHERE r.participant_id=p_id AND (r.status IN ('pending','under_review') OR (r.status='approved' AND NOT EXISTS(SELECT 1 FROM public.course_enrollments e WHERE e.registration_id=r.id)))) OR EXISTS(SELECT 1 FROM public.course_enrollments WHERE participant_id=p_id AND status IN ('pending_confirmation','confirmed','in_progress')) THEN RAISE EXCEPTION 'Resolve participant registrations and active enrolments first.' USING ERRCODE='23514'; END IF;
 END IF;
 UPDATE public.academy_participants SET is_active=p_is_active,deactivated_by=CASE WHEN NOT p_is_active THEN auth.uid() END,deactivated_at=CASE WHEN NOT p_is_active THEN clock_timestamp() END,deactivation_reason=CASE WHEN NOT p_is_active THEN btrim(p_reason) END WHERE id=p_id;
 PERFORM private.write_academy_audit_log(CASE WHEN p_is_active THEN 'ACADEMY_PARTICIPANT_REACTIVATED' ELSE 'ACADEMY_PARTICIPANT_DEACTIVATED' END,'academy_participant',p_id);
 RETURN p_id;
END; $$;
REVOKE ALL ON FUNCTION public.set_academy_participant_active(uuid,timestamptz,boolean,text) FROM PUBLIC,anon,authenticated,service_role,bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.set_academy_participant_active(uuid,timestamptz,boolean,text) TO authenticated;
COMMIT;
