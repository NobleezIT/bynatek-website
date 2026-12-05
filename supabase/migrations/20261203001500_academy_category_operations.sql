BEGIN;

CREATE FUNCTION public.create_academy_category(p_name text, p_slug text, p_description text, p_display_order integer) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid;  v_action text;
BEGIN
  PERFORM private.require_academy_permission('academy.courses.manage');
  PERFORM private.lock_academy_integrity();
  INSERT INTO public.course_categories (name, slug, description, display_order) VALUES (p_name, p_slug, p_description, p_display_order) RETURNING id INTO v_id;
  PERFORM private.write_academy_audit_log('ACADEMY_CATEGORY_CREATED', 'course_category', v_id);

  RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.create_academy_category(text, text, text, integer) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.create_academy_category(text, text, text, integer) TO authenticated;

CREATE FUNCTION public.update_academy_category(p_id uuid, p_expected_updated_at timestamptz, p_name text, p_slug text, p_description text, p_display_order integer) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid; v_old public.course_categories%ROWTYPE; v_action text;
BEGIN
  PERFORM private.require_academy_permission('academy.courses.manage');
  PERFORM private.lock_academy_integrity();
  SELECT * INTO v_old FROM public.course_categories WHERE id=p_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Record not found.' USING ERRCODE='P0002'; END IF;
  IF p_expected_updated_at IS NULL OR v_old.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Record changed; reload before retrying.' USING ERRCODE='40001'; END IF;
  UPDATE public.course_categories SET name=p_name, slug=p_slug, description=p_description, display_order=p_display_order WHERE id=p_id RETURNING id INTO v_id;
  PERFORM private.write_academy_audit_log('ACADEMY_CATEGORY_UPDATED', 'course_category', v_id);

  RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.update_academy_category(uuid, timestamptz, text, text, text, integer) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.update_academy_category(uuid, timestamptz, text, text, text, integer) TO authenticated;

CREATE FUNCTION public.set_academy_category_active(p_id uuid, p_expected_updated_at timestamptz, p_is_active boolean) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid; v_old public.course_categories%ROWTYPE; v_action text;
BEGIN
  PERFORM private.require_academy_permission('academy.courses.manage');
  PERFORM private.lock_academy_integrity();
  SELECT * INTO v_old FROM public.course_categories WHERE id=p_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Record not found.' USING ERRCODE='P0002'; END IF;
  IF p_expected_updated_at IS NULL OR v_old.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Record changed; reload before retrying.' USING ERRCODE='40001'; END IF;
  IF p_is_active IS NULL OR p_is_active=v_old.is_active THEN RAISE EXCEPTION 'Invalid category transition.' USING ERRCODE='23514'; END IF;
  IF NOT p_is_active AND EXISTS (SELECT 1 FROM public.courses WHERE category_id=p_id AND status='published') THEN RAISE EXCEPTION 'Unpublish courses before deactivating category.' USING ERRCODE='23514'; END IF;
  UPDATE public.course_categories SET is_active=p_is_active WHERE id=p_id RETURNING id INTO v_id;
  v_action := CASE WHEN p_is_active THEN 'ACADEMY_CATEGORY_ACTIVATED' ELSE 'ACADEMY_CATEGORY_DEACTIVATED' END;
  PERFORM private.write_academy_audit_log(v_action, 'course_category', v_id);

  RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.set_academy_category_active(uuid, timestamptz, boolean) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.set_academy_category_active(uuid, timestamptz, boolean) TO authenticated;

COMMIT;
