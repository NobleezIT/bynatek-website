BEGIN;

CREATE FUNCTION public.create_academy_course(p_category_id uuid, p_title text, p_slug text, p_short_description text, p_description text, p_learning_objectives text[], p_curriculum jsonb, p_prerequisites text, p_difficulty_level text, p_default_duration_hours integer, p_default_fee numeric) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid;  v_action text;
BEGIN
  PERFORM private.require_academy_permission('academy.courses.manage');
  PERFORM private.lock_academy_integrity();
  INSERT INTO public.courses (category_id, title, slug, short_description, description, learning_objectives, curriculum, prerequisites, difficulty_level, default_duration_hours, default_fee, created_by) VALUES (p_category_id, p_title, p_slug, p_short_description, p_description, p_learning_objectives, p_curriculum, p_prerequisites, p_difficulty_level, p_default_duration_hours, p_default_fee, auth.uid()) RETURNING id INTO v_id;
  PERFORM private.write_academy_audit_log('ACADEMY_COURSE_CREATED', 'course', v_id);

  RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.create_academy_course(uuid, text, text, text, text, text[], jsonb, text, text, integer, numeric) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.create_academy_course(uuid, text, text, text, text, text[], jsonb, text, text, integer, numeric) TO authenticated;

CREATE FUNCTION public.update_academy_course(p_id uuid, p_expected_updated_at timestamptz, p_category_id uuid, p_title text, p_slug text, p_short_description text, p_description text, p_learning_objectives text[], p_curriculum jsonb, p_prerequisites text, p_difficulty_level text, p_default_duration_hours integer, p_default_fee numeric) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid; v_old public.courses%ROWTYPE; v_action text;
BEGIN
  PERFORM private.require_academy_permission('academy.courses.manage');
  PERFORM private.lock_academy_integrity();
  SELECT * INTO v_old FROM public.courses WHERE id=p_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Record not found.' USING ERRCODE='P0002'; END IF;
  IF p_expected_updated_at IS NULL OR v_old.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Record changed; reload before retrying.' USING ERRCODE='40001'; END IF;
  UPDATE public.courses SET category_id=p_category_id, title=p_title, slug=p_slug, short_description=p_short_description, description=p_description, learning_objectives=p_learning_objectives, curriculum=p_curriculum, prerequisites=p_prerequisites, difficulty_level=p_difficulty_level, default_duration_hours=p_default_duration_hours, default_fee=p_default_fee WHERE id=p_id RETURNING id INTO v_id;
  PERFORM private.write_academy_audit_log('ACADEMY_COURSE_UPDATED', 'course', v_id);

  RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.update_academy_course(uuid, timestamptz, uuid, text, text, text, text, text[], jsonb, text, text, integer, numeric) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.update_academy_course(uuid, timestamptz, uuid, text, text, text, text, text[], jsonb, text, text, integer, numeric) TO authenticated;

CREATE FUNCTION public.set_academy_course_status(p_id uuid, p_expected_updated_at timestamptz, p_status text) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid; v_old public.courses%ROWTYPE; v_action text;
BEGIN
  PERFORM private.require_academy_permission('academy.courses.manage');
  PERFORM private.lock_academy_integrity();
  SELECT * INTO v_old FROM public.courses WHERE id=p_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Record not found.' USING ERRCODE='P0002'; END IF;
  IF p_expected_updated_at IS NULL OR v_old.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Record changed; reload before retrying.' USING ERRCODE='40001'; END IF;
  IF p_status IS NULL OR p_status=v_old.status OR p_status NOT IN ('draft','published','archived') THEN RAISE EXCEPTION 'Invalid course transition.' USING ERRCODE='23514'; END IF;
  IF p_status='archived' THEN PERFORM private.require_academy_permission('academy.courses.archive'); ELSE PERFORM private.require_academy_permission('academy.courses.publish'); END IF;
  IF p_status<>'published' AND EXISTS (SELECT 1 FROM public.course_cohorts WHERE course_id=p_id AND audience_type='public' AND status='registration_open') THEN RAISE EXCEPTION 'Close public registration before unpublishing or archiving.' USING ERRCODE='23514'; END IF;
  UPDATE public.courses SET status=p_status, published_at=CASE WHEN p_status='published' THEN clock_timestamp() ELSE published_at END, published_by=CASE WHEN p_status='published' THEN auth.uid() ELSE published_by END WHERE id=p_id RETURNING id INTO v_id;
  v_action := CASE p_status WHEN 'published' THEN 'ACADEMY_COURSE_PUBLISHED' WHEN 'draft' THEN 'ACADEMY_COURSE_UNPUBLISHED' ELSE 'ACADEMY_COURSE_ARCHIVED' END;
  PERFORM private.write_academy_audit_log(v_action, 'course', v_id);

  RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.set_academy_course_status(uuid, timestamptz, text) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.set_academy_course_status(uuid, timestamptz, text) TO authenticated;

COMMIT;
