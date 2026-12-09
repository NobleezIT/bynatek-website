BEGIN;

CREATE FUNCTION public.list_service_categories(p_department text, p_id uuid DEFAULT NULL, p_parent_id uuid DEFAULT NULL, p_limit integer DEFAULT 25, p_offset integer DEFAULT 0)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_result jsonb;
BEGIN
    PERFORM private.require_service_permission('services.catalog.manage', p_department);
    IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR p_offset IS NULL OR p_offset < 0 THEN
        RAISE EXCEPTION 'Invalid pagination' USING ERRCODE = '22023';
    END IF;
    SELECT COALESCE(jsonb_agg(q.item ORDER BY q.ordinal), '[]'::jsonb) INTO v_result
    FROM (SELECT jsonb_build_object(
            'id', t.id,
            'department', t.department,
            'name', t.name,
            'slug', t.slug,
            'description', t.description,
            'display_order', t.display_order,
            'is_active', t.is_active,
            'created_at', t.created_at,
            'updated_at', t.updated_at
        ) AS item, row_number() OVER (ORDER BY t.display_order,t.name,t.id) AS ordinal
        FROM public.service_categories t
        WHERE t.department = p_department AND (p_id IS NULL OR t.id = p_id) AND p_parent_id IS NULL
        ORDER BY t.display_order,t.name,t.id LIMIT p_limit OFFSET p_offset) q;
    RETURN v_result;
END; $$;
REVOKE ALL ON FUNCTION public.list_service_categories(text, uuid, uuid, integer, integer) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.list_service_categories(text, uuid, uuid, integer, integer) TO authenticated;

CREATE FUNCTION public.list_service_catalog(p_department text, p_id uuid DEFAULT NULL, p_parent_id uuid DEFAULT NULL, p_limit integer DEFAULT 25, p_offset integer DEFAULT 0)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_result jsonb;
BEGIN
    PERFORM private.require_service_permission('services.catalog.manage', p_department);
    IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR p_offset IS NULL OR p_offset < 0 THEN
        RAISE EXCEPTION 'Invalid pagination' USING ERRCODE = '22023';
    END IF;
    SELECT COALESCE(jsonb_agg(q.item ORDER BY q.ordinal), '[]'::jsonb) INTO v_result
    FROM (SELECT jsonb_build_object(
            'id', t.id,
            'category_id', t.category_id,
            'department', t.department,
            'name', t.name,
            'slug', t.slug,
            'description', t.description,
            'features', t.features,
            'form_template', t.form_template,
            'form_version', t.form_version,
            'delivery_modes', t.delivery_modes,
            'status', t.status,
            'display_order', t.display_order,
            'published_at', t.published_at,
            'created_at', t.created_at,
            'updated_at', t.updated_at,
            'category_name', c.name
        ) AS item, row_number() OVER (ORDER BY t.display_order,t.name,t.id) AS ordinal
        FROM public.service_catalog t JOIN public.service_categories c ON c.id=t.category_id AND c.department=t.department
        WHERE t.department = p_department AND (p_id IS NULL OR t.id = p_id) AND (p_parent_id IS NULL OR t.category_id=p_parent_id)
        ORDER BY t.display_order,t.name,t.id LIMIT p_limit OFFSET p_offset) q;
    RETURN v_result;
END; $$;
REVOKE ALL ON FUNCTION public.list_service_catalog(text, uuid, uuid, integer, integer) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.list_service_catalog(text, uuid, uuid, integer, integer) TO authenticated;

CREATE FUNCTION public.list_service_requests(p_department text, p_id uuid DEFAULT NULL, p_parent_id uuid DEFAULT NULL, p_limit integer DEFAULT 25, p_offset integer DEFAULT 0)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_result jsonb;
BEGIN
    PERFORM private.require_service_permission('services.requests.view', p_department);
    IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR p_offset IS NULL OR p_offset < 0 THEN
        RAISE EXCEPTION 'Invalid pagination' USING ERRCODE = '22023';
    END IF;
    SELECT COALESCE(jsonb_agg(q.item ORDER BY q.ordinal), '[]'::jsonb) INTO v_result
    FROM (SELECT jsonb_build_object(
            'id', t.id,
            'request_reference', t.request_reference,
            'department', t.department,
            'service_id', t.service_id,
            'customer_id', t.customer_id,
            'customer_registration_request_id', t.customer_registration_request_id,
            'submitted_customer_type', t.submitted_customer_type,
            'submitted_full_name', t.submitted_full_name,
            'submitted_organisation_name', t.submitted_organisation_name,
            'submitted_email', t.submitted_email,
            'submitted_phone', t.submitted_phone,
            'description', t.description,
            'form_template', t.form_template,
            'form_version', t.form_version,
            'request_details', t.request_details,
            'delivery_mode', t.delivery_mode,
            'delivery_state', t.delivery_state,
            'delivery_city', t.delivery_city,
            'preferred_date', t.preferred_date,
            'estimated_budget', t.estimated_budget,
            'privacy_notice_version', t.privacy_notice_version,
            'privacy_acknowledged_at', t.privacy_acknowledged_at,
            'source', t.source,
            'status', t.status,
            'assigned_to', t.assigned_to,
            'reviewed_by', t.reviewed_by,
            'reviewed_at', t.reviewed_at,
            'completed_at', t.completed_at,
            'closed_at', t.closed_at,
            'status_reason', t.status_reason,
            'created_at', t.created_at,
            'updated_at', t.updated_at,
            'service_name', c.name
        ) AS item, row_number() OVER (ORDER BY t.created_at DESC,t.id) AS ordinal
        FROM public.service_requests t JOIN public.service_catalog c ON c.id=t.service_id AND c.department=t.department
        WHERE t.department = p_department AND (p_id IS NULL OR t.id = p_id) AND (p_parent_id IS NULL OR t.customer_id=p_parent_id)
        ORDER BY t.created_at DESC,t.id LIMIT p_limit OFFSET p_offset) q;
    RETURN v_result;
END; $$;
REVOKE ALL ON FUNCTION public.list_service_requests(text, uuid, uuid, integer, integer) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.list_service_requests(text, uuid, uuid, integer, integer) TO authenticated;

CREATE FUNCTION public.list_service_request_notes(p_department text, p_id uuid DEFAULT NULL, p_parent_id uuid DEFAULT NULL, p_limit integer DEFAULT 25, p_offset integer DEFAULT 0)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_result jsonb;
BEGIN
    PERFORM private.require_service_permission('services.requests.view', p_department);
    IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR p_offset IS NULL OR p_offset < 0 THEN
        RAISE EXCEPTION 'Invalid pagination' USING ERRCODE = '22023';
    END IF;
    SELECT COALESCE(jsonb_agg(q.item ORDER BY q.ordinal), '[]'::jsonb) INTO v_result
    FROM (SELECT jsonb_build_object(
            'id', t.id,
            'service_request_id', t.service_request_id,
            'note_type', t.note_type,
            'note', t.note,
            'created_by', t.created_by,
            'created_at', t.created_at
        ) AS item, row_number() OVER (ORDER BY t.created_at DESC,t.id) AS ordinal
        FROM public.service_request_notes t JOIN public.service_requests r ON r.id=t.service_request_id
        WHERE r.department = p_department AND (p_id IS NULL OR t.id = p_id) AND (p_parent_id IS NULL OR t.service_request_id=p_parent_id)
        ORDER BY t.created_at DESC,t.id LIMIT p_limit OFFSET p_offset) q;
    RETURN v_result;
END; $$;
REVOKE ALL ON FUNCTION public.list_service_request_notes(text, uuid, uuid, integer, integer) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.list_service_request_notes(text, uuid, uuid, integer, integer) TO authenticated;

CREATE FUNCTION public.list_service_quotations(p_department text, p_id uuid DEFAULT NULL, p_parent_id uuid DEFAULT NULL, p_limit integer DEFAULT 25, p_offset integer DEFAULT 0)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_result jsonb;
BEGIN
    PERFORM private.require_service_permission('services.requests.view', p_department);
    IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR p_offset IS NULL OR p_offset < 0 THEN
        RAISE EXCEPTION 'Invalid pagination' USING ERRCODE = '22023';
    END IF;
    SELECT COALESCE(jsonb_agg(q.item ORDER BY q.ordinal), '[]'::jsonb) INTO v_result
    FROM (SELECT jsonb_build_object(
            'id', t.id,
            'quotation_reference', t.quotation_reference,
            'service_request_id', t.service_request_id,
            'revision_number', t.revision_number,
            'previous_quotation_id', t.previous_quotation_id,
            'scope_of_work', t.scope_of_work,
            'delivery_timeframe', t.delivery_timeframe,
            'terms', t.terms,
            'currency', t.currency,
            'subtotal', t.subtotal,
            'discount_amount', t.discount_amount,
            'tax_amount', t.tax_amount,
            'total_amount', t.total_amount,
            'required_initial_payment', t.required_initial_payment,
            'payment_terms', t.payment_terms,
            'status', t.status,
            'valid_until', t.valid_until,
            'issued_by', t.issued_by,
            'issued_at', t.issued_at,
            'accepted_by', t.accepted_by,
            'accepted_at', t.accepted_at,
            'acceptance_method', t.acceptance_method,
            'acceptance_evidence', t.acceptance_evidence,
            'status_reason', t.status_reason,
            'created_at', t.created_at,
            'updated_at', t.updated_at,
            'request_reference', r.request_reference
        ) AS item, row_number() OVER (ORDER BY t.created_at DESC,t.id) AS ordinal
        FROM public.quotations t JOIN public.service_requests r ON r.id=t.service_request_id
        WHERE r.department = p_department AND (p_id IS NULL OR t.id = p_id) AND (p_parent_id IS NULL OR t.service_request_id=p_parent_id)
        ORDER BY t.created_at DESC,t.id LIMIT p_limit OFFSET p_offset) q;
    RETURN v_result;
END; $$;
REVOKE ALL ON FUNCTION public.list_service_quotations(text, uuid, uuid, integer, integer) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.list_service_quotations(text, uuid, uuid, integer, integer) TO authenticated;

CREATE FUNCTION public.list_service_quotation_items(p_department text, p_id uuid DEFAULT NULL, p_parent_id uuid DEFAULT NULL, p_limit integer DEFAULT 25, p_offset integer DEFAULT 0)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_result jsonb;
BEGIN
    PERFORM private.require_service_permission('services.requests.view', p_department);
    IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR p_offset IS NULL OR p_offset < 0 THEN
        RAISE EXCEPTION 'Invalid pagination' USING ERRCODE = '22023';
    END IF;
    SELECT COALESCE(jsonb_agg(q.item ORDER BY q.ordinal), '[]'::jsonb) INTO v_result
    FROM (SELECT jsonb_build_object(
            'id', t.id,
            'quotation_id', t.quotation_id,
            'description', t.description,
            'quantity', t.quantity,
            'unit_price', t.unit_price,
            'line_total', t.line_total,
            'display_order', t.display_order,
            'created_at', t.created_at,
            'updated_at', t.updated_at
        ) AS item, row_number() OVER (ORDER BY t.display_order,t.id) AS ordinal
        FROM public.quotation_items t JOIN public.quotations q ON q.id=t.quotation_id JOIN public.service_requests r ON r.id=q.service_request_id
        WHERE r.department = p_department AND (p_id IS NULL OR t.id = p_id) AND (p_parent_id IS NULL OR t.quotation_id=p_parent_id)
        ORDER BY t.display_order,t.id LIMIT p_limit OFFSET p_offset) q;
    RETURN v_result;
END; $$;
REVOKE ALL ON FUNCTION public.list_service_quotation_items(text, uuid, uuid, integer, integer) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.list_service_quotation_items(text, uuid, uuid, integer, integer) TO authenticated;

CREATE FUNCTION public.list_service_payments(p_department text, p_id uuid DEFAULT NULL, p_parent_id uuid DEFAULT NULL, p_limit integer DEFAULT 25, p_offset integer DEFAULT 0)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_result jsonb;
BEGIN
    PERFORM private.require_service_permission('services.finance.view', p_department);
    IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR p_offset IS NULL OR p_offset < 0 THEN
        RAISE EXCEPTION 'Invalid pagination' USING ERRCODE = '22023';
    END IF;
    SELECT COALESCE(jsonb_agg(q.item ORDER BY q.ordinal), '[]'::jsonb) INTO v_result
    FROM (SELECT jsonb_build_object(
            'id', t.id,
            'payment_reference', t.payment_reference,
            'customer_id', t.customer_id,
            'department', t.department,
            'transaction_type', t.transaction_type,
            'original_payment_id', t.original_payment_id,
            'amount', t.amount,
            'currency', t.currency,
            'payment_method', t.payment_method,
            'transaction_reference', t.transaction_reference,
            'payment_date', t.payment_date,
            'verification_status', t.verification_status,
            'recording_notes', t.recording_notes,
            'reversal_reason', t.reversal_reason,
            'recorded_by', t.recorded_by,
            'verified_by', t.verified_by,
            'verified_at', t.verified_at,
            'verification_notes', t.verification_notes,
            'created_at', t.created_at,
            'updated_at', t.updated_at,
            'available_amount', private.service_payment_available_amount(t.id)
        ) AS item, row_number() OVER (ORDER BY t.created_at DESC,t.id) AS ordinal
        FROM public.service_payments t
        WHERE t.department = p_department AND (p_id IS NULL OR t.id = p_id) AND (p_parent_id IS NULL OR t.customer_id=p_parent_id)
        ORDER BY t.created_at DESC,t.id LIMIT p_limit OFFSET p_offset) q;
    RETURN v_result;
END; $$;
REVOKE ALL ON FUNCTION public.list_service_payments(text, uuid, uuid, integer, integer) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.list_service_payments(text, uuid, uuid, integer, integer) TO authenticated;

CREATE FUNCTION public.list_service_payment_allocations(p_department text, p_id uuid DEFAULT NULL, p_parent_id uuid DEFAULT NULL, p_limit integer DEFAULT 25, p_offset integer DEFAULT 0)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_result jsonb;
BEGIN
    PERFORM private.require_service_permission('services.finance.view', p_department);
    IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR p_offset IS NULL OR p_offset < 0 THEN
        RAISE EXCEPTION 'Invalid pagination' USING ERRCODE = '22023';
    END IF;
    SELECT COALESCE(jsonb_agg(q.item ORDER BY q.ordinal), '[]'::jsonb) INTO v_result
    FROM (SELECT jsonb_build_object(
            'id', t.id,
            'payment_id', t.payment_id,
            'quotation_id', t.quotation_id,
            'allocation_type', t.allocation_type,
            'original_allocation_id', t.original_allocation_id,
            'allocated_amount', t.allocated_amount,
            'allocation_notes', t.allocation_notes,
            'allocated_by', t.allocated_by,
            'created_at', t.created_at,
            'payment_reference', p.payment_reference,
            'quotation_reference', q.quotation_reference
        ) AS item, row_number() OVER (ORDER BY t.created_at DESC,t.id) AS ordinal
        FROM public.service_payment_allocations t JOIN public.service_payments p ON p.id=t.payment_id JOIN public.quotations q ON q.id=t.quotation_id JOIN public.service_requests r ON r.id=q.service_request_id
        WHERE p.department = p_department AND r.department = p_department AND (p_id IS NULL OR t.id = p_id) AND (p_parent_id IS NULL OR t.payment_id=p_parent_id)
        ORDER BY t.created_at DESC,t.id LIMIT p_limit OFFSET p_offset) q;
    RETURN v_result;
END; $$;
REVOKE ALL ON FUNCTION public.list_service_payment_allocations(text, uuid, uuid, integer, integer) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.list_service_payment_allocations(text, uuid, uuid, integer, integer) TO authenticated;

CREATE FUNCTION public.list_service_financial_summaries(p_department text, p_id uuid DEFAULT NULL, p_parent_id uuid DEFAULT NULL, p_limit integer DEFAULT 25, p_offset integer DEFAULT 0)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_result jsonb;
BEGIN
    PERFORM private.require_service_permission('services.finance.view', p_department);
    IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR p_offset IS NULL OR p_offset < 0 THEN
        RAISE EXCEPTION 'Invalid pagination' USING ERRCODE = '22023';
    END IF;
    SELECT COALESCE(jsonb_agg(q.item ORDER BY q.ordinal), '[]'::jsonb) INTO v_result
    FROM (SELECT jsonb_build_object(
            'id', t.id,
            'quotation_reference', t.quotation_reference,
            'service_request_id', t.service_request_id,
            'currency', t.currency,
            'request_reference', r.request_reference,
            'customer_id', r.customer_id,
            'quotation_total', s.quotation_total,
            'required_initial_payment', s.required_initial_payment,
            'net_paid', s.net_paid,
            'outstanding_balance', s.outstanding_balance,
            'initial_payment_shortfall', s.initial_payment_shortfall,
            'payment_status', s.payment_status
        ) AS item, row_number() OVER (ORDER BY t.created_at DESC,t.id) AS ordinal
        FROM public.quotations t JOIN public.service_requests r ON r.id=t.service_request_id CROSS JOIN LATERAL private.service_quotation_financial_summary(t.id) s
        WHERE r.department = p_department AND t.status='accepted' AND (p_id IS NULL OR t.id = p_id) AND (p_parent_id IS NULL OR t.service_request_id=p_parent_id)
        ORDER BY t.created_at DESC,t.id LIMIT p_limit OFFSET p_offset) q;
    RETURN v_result;
END; $$;
REVOKE ALL ON FUNCTION public.list_service_financial_summaries(text, uuid, uuid, integer, integer) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.list_service_financial_summaries(text, uuid, uuid, integer, integer) TO authenticated;

COMMIT;
