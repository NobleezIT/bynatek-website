BEGIN;

CREATE FUNCTION public.create_service_category(p_department text, p_name text, p_slug text, p_description text, p_display_order integer) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid; 
BEGIN
PERFORM private.require_service_permission('services.catalog.manage',p_department);
PERFORM private.lock_service_integrity();

INSERT INTO public.service_categories(department,name,slug,description,display_order,created_by) VALUES(p_department,p_name,p_slug,p_description,p_display_order,auth.uid()) RETURNING id INTO v_id;
INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details) VALUES(auth.uid(),'SERVICE_CATEGORY_CREATED','service_category',v_id,jsonb_build_object('module','services'));
RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.create_service_category(text, text, text, text, integer) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.create_service_category(text, text, text, text, integer) TO authenticated;

CREATE FUNCTION public.update_service_category(p_id uuid, p_expected_updated_at timestamptz, p_name text, p_slug text, p_description text, p_display_order integer) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid; v_old public.service_categories%ROWTYPE;
BEGIN
PERFORM private.lock_service_integrity();
SELECT * INTO v_old FROM public.service_categories WHERE id=p_id FOR UPDATE;
IF NOT FOUND THEN RAISE EXCEPTION 'Record unavailable' USING ERRCODE='42501'; END IF;
PERFORM private.require_service_permission('services.catalog.manage',v_old.department);
IF p_expected_updated_at IS NULL OR v_old.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Reload changed record' USING ERRCODE='40001'; END IF;

UPDATE public.service_categories SET name=p_name,slug=p_slug,description=p_description,display_order=p_display_order WHERE id=p_id RETURNING id INTO v_id;
INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details) VALUES(auth.uid(),'SERVICE_CATEGORY_UPDATED','service_category',v_id,jsonb_build_object('module','services'));
RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.update_service_category(uuid, timestamptz, text, text, text, integer) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.update_service_category(uuid, timestamptz, text, text, text, integer) TO authenticated;

CREATE FUNCTION public.create_service_catalog_entry(p_department text, p_category_id uuid, p_name text, p_slug text, p_description text, p_display_order integer, p_features text[], p_form_template text, p_delivery_modes text[]) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid; 
BEGIN
PERFORM private.require_service_permission('services.catalog.manage',p_department);
PERFORM private.lock_service_integrity();
IF NOT EXISTS (SELECT 1 FROM public.service_categories WHERE id=p_category_id AND department=p_department AND is_active) THEN RAISE EXCEPTION 'Active category required' USING ERRCODE='23514'; END IF;
IF p_form_template IS NULL OR NOT (CASE WHEN p_department='professional_services' THEN p_form_template IN ('data-analytics','research-support','business-registration','business-consultancy') ELSE p_form_template IN ('computer-support','networking','web-solutions','it-consultancy') END) THEN RAISE EXCEPTION 'Invalid department template' USING ERRCODE='23514'; END IF;
INSERT INTO public.service_catalog(department,category_id,name,slug,description,display_order,features,form_template,delivery_modes,created_by) VALUES(p_department,p_category_id,p_name,p_slug,p_description,p_display_order,p_features,p_form_template,p_delivery_modes,auth.uid()) RETURNING id INTO v_id;
INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details) VALUES(auth.uid(),'SERVICE_CATALOG_CREATED','service_catalog',v_id,jsonb_build_object('module','services'));
RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.create_service_catalog_entry(text, uuid, text, text, text, integer, text[], text, text[]) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.create_service_catalog_entry(text, uuid, text, text, text, integer, text[], text, text[]) TO authenticated;

CREATE FUNCTION public.update_service_catalog_entry(p_id uuid, p_expected_updated_at timestamptz, p_category_id uuid, p_name text, p_slug text, p_description text, p_display_order integer, p_features text[], p_form_template text, p_delivery_modes text[]) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid; v_old public.service_catalog%ROWTYPE;
BEGIN
PERFORM private.lock_service_integrity();
SELECT * INTO v_old FROM public.service_catalog WHERE id=p_id FOR UPDATE;
IF NOT FOUND THEN RAISE EXCEPTION 'Record unavailable' USING ERRCODE='42501'; END IF;
PERFORM private.require_service_permission('services.catalog.manage',v_old.department);
IF p_expected_updated_at IS NULL OR v_old.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Reload changed record' USING ERRCODE='40001'; END IF;
IF NOT EXISTS (SELECT 1 FROM public.service_categories WHERE id=p_category_id AND department=v_old.department AND is_active) THEN RAISE EXCEPTION 'Active category required' USING ERRCODE='23514'; END IF;
IF p_form_template IS NULL OR NOT (CASE WHEN v_old.department='professional_services' THEN p_form_template IN ('data-analytics','research-support','business-registration','business-consultancy') ELSE p_form_template IN ('computer-support','networking','web-solutions','it-consultancy') END) THEN RAISE EXCEPTION 'Invalid department template' USING ERRCODE='23514'; END IF;
IF v_old.form_template IS DISTINCT FROM p_form_template AND EXISTS (SELECT 1 FROM public.service_requests WHERE service_id=p_id) THEN RAISE EXCEPTION 'Template already in use' USING ERRCODE='23514'; END IF;
UPDATE public.service_catalog SET category_id=p_category_id,name=p_name,slug=p_slug,description=p_description,display_order=p_display_order,features=p_features,form_template=p_form_template,delivery_modes=p_delivery_modes WHERE id=p_id RETURNING id INTO v_id;
INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details) VALUES(auth.uid(),'SERVICE_CATALOG_UPDATED','service_catalog',v_id,jsonb_build_object('module','services'));
RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.update_service_catalog_entry(uuid, timestamptz, uuid, text, text, text, integer, text[], text, text[]) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.update_service_catalog_entry(uuid, timestamptz, uuid, text, text, text, integer, text[], text, text[]) TO authenticated;

CREATE FUNCTION public.set_service_category_active(p_id uuid, p_expected_updated_at timestamptz, p_is_active boolean) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid; v_old public.service_categories%ROWTYPE;
BEGIN
PERFORM private.lock_service_integrity();
SELECT * INTO v_old FROM public.service_categories WHERE id=p_id FOR UPDATE;
IF NOT FOUND THEN RAISE EXCEPTION 'Record unavailable' USING ERRCODE='42501'; END IF;
PERFORM private.require_service_permission('services.catalog.manage',v_old.department);
IF p_expected_updated_at IS NULL OR v_old.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Reload changed record' USING ERRCODE='40001'; END IF;
IF p_is_active IS NULL OR p_is_active=v_old.is_active OR (NOT p_is_active AND EXISTS(SELECT 1 FROM public.service_catalog WHERE category_id=p_id AND status='published')) THEN RAISE EXCEPTION 'Invalid category transition' USING ERRCODE='23514'; END IF;
UPDATE public.service_categories SET is_active=p_is_active WHERE id=p_id RETURNING id INTO v_id;
INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details) VALUES(auth.uid(),'SERVICE_CATEGORY_STATUS_CHANGED','service_category',v_id,jsonb_build_object('module','services'));
RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.set_service_category_active(uuid, timestamptz, boolean) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.set_service_category_active(uuid, timestamptz, boolean) TO authenticated;

CREATE FUNCTION public.set_service_catalog_status(p_id uuid, p_expected_updated_at timestamptz, p_status text) RETURNS uuid
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid; v_old public.service_catalog%ROWTYPE;
BEGIN
PERFORM private.lock_service_integrity();
SELECT * INTO v_old FROM public.service_catalog WHERE id=p_id FOR UPDATE;
IF NOT FOUND THEN RAISE EXCEPTION 'Record unavailable' USING ERRCODE='42501'; END IF;
PERFORM private.require_service_permission('services.catalog.manage',v_old.department);
IF p_expected_updated_at IS NULL OR v_old.updated_at IS DISTINCT FROM p_expected_updated_at THEN RAISE EXCEPTION 'Reload changed record' USING ERRCODE='40001'; END IF;
IF p_status IS NULL OR p_status NOT IN ('draft','published','archived') OR p_status=v_old.status THEN RAISE EXCEPTION 'Invalid status' USING ERRCODE='23514'; END IF;
IF p_status='published' AND NOT EXISTS(SELECT 1 FROM public.service_categories WHERE id=v_old.category_id AND is_active) THEN RAISE EXCEPTION 'Active category required' USING ERRCODE='23514'; END IF;
UPDATE public.service_catalog SET status=p_status,published_at=CASE WHEN p_status='published' THEN clock_timestamp() ELSE published_at END,published_by=CASE WHEN p_status='published' THEN auth.uid() ELSE published_by END WHERE id=p_id RETURNING id INTO v_id;
INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details) VALUES(auth.uid(),'SERVICE_CATALOG_STATUS_CHANGED','service_catalog',v_id,jsonb_build_object('module','services'));
RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.set_service_catalog_status(uuid, timestamptz, text) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.set_service_catalog_status(uuid, timestamptz, text) TO authenticated;

COMMIT;
