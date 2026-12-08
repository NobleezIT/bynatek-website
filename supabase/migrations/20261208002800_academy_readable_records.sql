BEGIN;

-- Existing read permissions and pagination retained; customer labels respect existing customer visibility.

CREATE OR REPLACE FUNCTION public.list_academy_courses(p_id uuid DEFAULT NULL, p_limit integer DEFAULT 25, p_offset integer DEFAULT 0)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_result jsonb;
BEGIN
    PERFORM private.require_academy_permission('academy.courses.view');
    IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR p_offset IS NULL OR p_offset < 0 THEN
        RAISE EXCEPTION 'Invalid pagination' USING ERRCODE = '22023';
    END IF;
    SELECT COALESCE(jsonb_agg(q.item ORDER BY q.ordinal), '[]'::jsonb) INTO v_result
    FROM (SELECT jsonb_build_object(
            'id', t.id,
            'category_name', k.name,

            'category_id', t.category_id,
            'title', t.title,
            'slug', t.slug,
            'short_description', t.short_description,
            'description', t.description,
            'learning_objectives', t.learning_objectives,
            'curriculum', t.curriculum,
            'prerequisites', t.prerequisites,
            'difficulty_level', t.difficulty_level,
            'default_duration_hours', t.default_duration_hours,
            'default_fee', t.default_fee::text,
            'currency', t.currency,
            'status', t.status,
            'published_at', t.published_at,
            'created_at', t.created_at,
            'updated_at', t.updated_at
        ) AS item, row_number() OVER (ORDER BY t.title, t.id) AS ordinal
        FROM public.courses t LEFT JOIN public.course_categories k ON k.id = t.category_id
        WHERE (p_id IS NULL OR t.id = p_id)
        ORDER BY t.title, t.id LIMIT p_limit OFFSET p_offset) q;
    RETURN v_result;
END; $$;

REVOKE ALL ON FUNCTION public.list_academy_courses(uuid, integer, integer) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;

GRANT EXECUTE ON FUNCTION public.list_academy_courses(uuid, integer, integer) TO authenticated;

CREATE OR REPLACE FUNCTION public.list_academy_cohorts(p_id uuid DEFAULT NULL, p_limit integer DEFAULT 25, p_offset integer DEFAULT 0)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_result jsonb;
BEGIN
    PERFORM private.require_academy_permission('academy.cohorts.view');
    IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR p_offset IS NULL OR p_offset < 0 THEN
        RAISE EXCEPTION 'Invalid pagination' USING ERRCODE = '22023';
    END IF;
    SELECT COALESCE(jsonb_agg(q.item ORDER BY q.ordinal), '[]'::jsonb) INTO v_result
    FROM (SELECT jsonb_build_object(
            'id', t.id,
            'course_title', c.title,

            'course_id', t.course_id,
            'cohort_reference', t.cohort_reference,
            'name', t.name,
            'delivery_mode', t.delivery_mode,
            'audience_type', t.audience_type,
            'start_date', t.start_date,
            'end_date', t.end_date,
            'registration_opens_at', t.registration_opens_at,
            'registration_closes_at', t.registration_closes_at,
            'schedule', t.schedule,
            'venue', t.venue,
            'capacity', t.capacity,
            'reservation_duration_hours', t.reservation_duration_hours,
            'fee', t.fee::text,
            'currency', t.currency,
            'instalments_allowed', t.instalments_allowed,
            'minimum_initial_payment', t.minimum_initial_payment::text,
            'payment_deadline', t.payment_deadline,
            'status', t.status,
            'created_at', t.created_at,
            'updated_at', t.updated_at
        ) AS item, row_number() OVER (ORDER BY t.created_at DESC, t.id) AS ordinal
        FROM public.course_cohorts t LEFT JOIN public.courses c ON c.id = t.course_id
        WHERE (p_id IS NULL OR t.id = p_id)
        ORDER BY t.created_at DESC, t.id LIMIT p_limit OFFSET p_offset) q;
    RETURN v_result;
END; $$;

REVOKE ALL ON FUNCTION public.list_academy_cohorts(uuid, integer, integer) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;

GRANT EXECUTE ON FUNCTION public.list_academy_cohorts(uuid, integer, integer) TO authenticated;

CREATE OR REPLACE FUNCTION public.list_academy_participants(p_id uuid DEFAULT NULL, p_limit integer DEFAULT 25, p_offset integer DEFAULT 0)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_result jsonb;
BEGIN
    PERFORM private.require_academy_permission('academy.manage');
    IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR p_offset IS NULL OR p_offset < 0 THEN
        RAISE EXCEPTION 'Invalid pagination' USING ERRCODE = '22023';
    END IF;
    SELECT COALESCE(jsonb_agg(q.item ORDER BY q.ordinal), '[]'::jsonb) INTO v_result
    FROM (SELECT jsonb_build_object(
            'id', t.id,
            'customer_name', CASE WHEN private.can_view_customer(cu.id) THEN COALESCE(cu.organisation_name, cu.full_name) ELSE NULL END,
            'customer_reference', CASE WHEN private.can_view_customer(cu.id) THEN cu.customer_reference ELSE NULL END,
            'learner_name', COALESCE(CASE WHEN private.can_view_customer(ic.id) THEN COALESCE(ic.organisation_name, ic.full_name) ELSE NULL END, t.participant_name, CASE WHEN private.can_view_customer(cu.id) THEN COALESCE(cu.organisation_name, cu.full_name) ELSE NULL END),

            'participant_reference', t.participant_reference,
            'customer_id', t.customer_id,
            'individual_customer_id', t.individual_customer_id,
            'participant_type', t.participant_type,
            'participant_name', t.participant_name,
            'age_group', t.age_group,
            'guardian_relationship', t.guardian_relationship,
            'is_active', t.is_active,
            'created_at', t.created_at,
            'updated_at', t.updated_at
        ) AS item, row_number() OVER (ORDER BY t.created_at DESC, t.id) AS ordinal
        FROM public.academy_participants t LEFT JOIN public.customers cu ON cu.id = t.customer_id LEFT JOIN public.customers ic ON ic.id = t.individual_customer_id
        WHERE (p_id IS NULL OR t.id = p_id)
        ORDER BY t.created_at DESC, t.id LIMIT p_limit OFFSET p_offset) q;
    RETURN v_result;
END; $$;

REVOKE ALL ON FUNCTION public.list_academy_participants(uuid, integer, integer) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;

GRANT EXECUTE ON FUNCTION public.list_academy_participants(uuid, integer, integer) TO authenticated;

CREATE OR REPLACE FUNCTION public.list_academy_registrations(p_id uuid DEFAULT NULL, p_limit integer DEFAULT 25, p_offset integer DEFAULT 0)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_result jsonb;
BEGIN
    PERFORM private.require_academy_permission('academy.registrations.view');
    IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR p_offset IS NULL OR p_offset < 0 THEN
        RAISE EXCEPTION 'Invalid pagination' USING ERRCODE = '22023';
    END IF;
    SELECT COALESCE(jsonb_agg(q.item ORDER BY q.ordinal), '[]'::jsonb) INTO v_result
    FROM (SELECT jsonb_build_object(
            'id', t.id,
            'cohort_name', h.name,
            'course_title', c.title,
            'customer_name', CASE WHEN private.can_view_customer(cu.id) THEN COALESCE(cu.organisation_name, cu.full_name) ELSE NULL END,
            'customer_reference', CASE WHEN private.can_view_customer(cu.id) THEN cu.customer_reference ELSE NULL END,
            'linked_participant_reference', pt.participant_reference,

            'registration_reference', t.registration_reference,
            'group_registration_id', t.group_registration_id,
            'cohort_id', t.cohort_id,
            'customer_id', t.customer_id,
            'customer_registration_request_id', t.customer_registration_request_id,
            'participant_id', t.participant_id,
            'registration_type', t.registration_type,
            'submitted_full_name', t.submitted_full_name,
            'submitted_organisation_name', t.submitted_organisation_name,
            'submitted_email', t.submitted_email,
            'submitted_phone', t.submitted_phone,
            'submitted_participant_name', t.submitted_participant_name,
            'submitted_age_group', t.submitted_age_group,
            'submitted_guardian_relationship', t.submitted_guardian_relationship,
            'privacy_notice_version', t.privacy_notice_version,
            'privacy_acknowledged_at', t.privacy_acknowledged_at,
            'guardian_consent_version', t.guardian_consent_version,
            'guardian_consent_at', t.guardian_consent_at,
            'consent_given_by_name', t.consent_given_by_name,
            'source', t.source,
            'status', t.status,
            'reviewed_at', t.reviewed_at,
            'review_notes', t.review_notes,
            'cancelled_at', t.cancelled_at,
            'cancellation_reason', t.cancellation_reason,
            'created_at', t.created_at,
            'updated_at', t.updated_at
        ) AS item, row_number() OVER (ORDER BY t.created_at DESC, t.id) AS ordinal
        FROM public.course_registrations t LEFT JOIN public.course_cohorts h ON h.id = t.cohort_id LEFT JOIN public.courses c ON c.id = h.course_id LEFT JOIN public.customers cu ON cu.id = t.customer_id LEFT JOIN public.academy_participants pt ON pt.id = t.participant_id
        WHERE (p_id IS NULL OR t.id = p_id)
        ORDER BY t.created_at DESC, t.id LIMIT p_limit OFFSET p_offset) q;
    RETURN v_result;
END; $$;

REVOKE ALL ON FUNCTION public.list_academy_registrations(uuid, integer, integer) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;

GRANT EXECUTE ON FUNCTION public.list_academy_registrations(uuid, integer, integer) TO authenticated;

CREATE OR REPLACE FUNCTION public.list_academy_enrollments(p_id uuid DEFAULT NULL, p_limit integer DEFAULT 25, p_offset integer DEFAULT 0)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_result jsonb;
BEGIN
    PERFORM private.require_academy_permission('academy.enrollments.view');
    IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR p_offset IS NULL OR p_offset < 0 THEN
        RAISE EXCEPTION 'Invalid pagination' USING ERRCODE = '22023';
    END IF;
    SELECT COALESCE(jsonb_agg(q.item ORDER BY q.ordinal), '[]'::jsonb) INTO v_result
    FROM (SELECT jsonb_build_object(
            'id', t.id,
            'cohort_name', h.name,
            'course_title', c.title,
            'customer_name', CASE WHEN private.can_view_customer(cu.id) THEN COALESCE(cu.organisation_name, cu.full_name) ELSE NULL END,
            'customer_reference', CASE WHEN private.can_view_customer(cu.id) THEN cu.customer_reference ELSE NULL END,
            'learner_name', CASE WHEN private.can_view_customer(cu.id) THEN CASE WHEN private.can_view_customer_full(cu.id) THEN COALESCE(CASE WHEN private.can_view_customer(ic.id) THEN COALESCE(ic.organisation_name, ic.full_name) ELSE NULL END, pt.participant_name, CASE WHEN private.can_view_customer(cu.id) THEN COALESCE(cu.organisation_name, cu.full_name) ELSE NULL END) ELSE CASE WHEN private.can_view_customer(cu.id) THEN COALESCE(cu.organisation_name, cu.full_name) ELSE NULL END END ELSE NULL END,

            'enrollment_reference', t.enrollment_reference,
            'cohort_id', t.cohort_id,
            'customer_id', t.customer_id,
            'registration_id', t.registration_id,
            'reserved_at', t.reserved_at,
            'reservation_expires_at', t.reservation_expires_at,
            'reservation_released_at', t.reservation_released_at,
            'original_fee', t.original_fee::text,
            'discount_amount', t.discount_amount::text,
            'agreed_fee', t.agreed_fee::text,
            'currency', t.currency,
            'instalments_allowed', t.instalments_allowed,
            'required_initial_payment', t.required_initial_payment::text,
            'payment_deadline', t.payment_deadline,
            'status', t.status,
            'created_at', t.created_at,
            'updated_at', t.updated_at
        ) AS item, row_number() OVER (ORDER BY t.created_at DESC, t.id) AS ordinal
        FROM public.course_enrollments t LEFT JOIN public.course_cohorts h ON h.id = t.cohort_id LEFT JOIN public.courses c ON c.id = h.course_id LEFT JOIN public.customers cu ON cu.id = t.customer_id LEFT JOIN public.academy_participants pt ON pt.id = t.participant_id LEFT JOIN public.customers ic ON ic.id = pt.individual_customer_id
        WHERE (p_id IS NULL OR t.id = p_id)
        ORDER BY t.created_at DESC, t.id LIMIT p_limit OFFSET p_offset) q;
    RETURN v_result;
END; $$;

REVOKE ALL ON FUNCTION public.list_academy_enrollments(uuid, integer, integer) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;

GRANT EXECUTE ON FUNCTION public.list_academy_enrollments(uuid, integer, integer) TO authenticated;

CREATE OR REPLACE FUNCTION public.list_academy_payments(p_id uuid DEFAULT NULL, p_limit integer DEFAULT 25, p_offset integer DEFAULT 0)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_result jsonb;
BEGIN
    PERFORM private.require_academy_permission('academy.payments.view');
    IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR p_offset IS NULL OR p_offset < 0 THEN
        RAISE EXCEPTION 'Invalid pagination' USING ERRCODE = '22023';
    END IF;
    SELECT COALESCE(jsonb_agg(q.item ORDER BY q.ordinal), '[]'::jsonb) INTO v_result
    FROM (SELECT jsonb_build_object(
            'id', t.id,
            'customer_name', CASE WHEN private.can_view_customer(cu.id) THEN COALESCE(cu.organisation_name, cu.full_name) ELSE NULL END,
            'customer_reference', CASE WHEN private.can_view_customer(cu.id) THEN cu.customer_reference ELSE NULL END,
            'original_payment_reference', op.payment_reference,

            'payment_reference', t.payment_reference,
            'customer_id', t.customer_id,
            'transaction_type', t.transaction_type,
            'original_payment_id', t.original_payment_id,
            'amount', t.amount::text,
            'currency', t.currency,
            'payment_method', t.payment_method,
            'transaction_reference', t.transaction_reference,
            'payment_date', t.payment_date,
            'verification_status', t.verification_status,
            'verified_at', t.verified_at,
            'created_at', t.created_at,
            'updated_at', t.updated_at
        ) AS item, row_number() OVER (ORDER BY t.created_at DESC, t.id) AS ordinal
        FROM public.academy_payments t LEFT JOIN public.customers cu ON cu.id = t.customer_id LEFT JOIN public.academy_payments op ON op.id = t.original_payment_id
        WHERE (p_id IS NULL OR t.id = p_id)
        ORDER BY t.created_at DESC, t.id LIMIT p_limit OFFSET p_offset) q;
    RETURN v_result;
END; $$;

REVOKE ALL ON FUNCTION public.list_academy_payments(uuid, integer, integer) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;

GRANT EXECUTE ON FUNCTION public.list_academy_payments(uuid, integer, integer) TO authenticated;

CREATE OR REPLACE FUNCTION public.list_academy_allocations(p_id uuid DEFAULT NULL, p_limit integer DEFAULT 25, p_offset integer DEFAULT 0)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_result jsonb;
BEGIN
    PERFORM private.require_academy_permission('academy.payments.view');
    IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR p_offset IS NULL OR p_offset < 0 THEN
        RAISE EXCEPTION 'Invalid pagination' USING ERRCODE = '22023';
    END IF;
    SELECT COALESCE(jsonb_agg(q.item ORDER BY q.ordinal), '[]'::jsonb) INTO v_result
    FROM (SELECT jsonb_build_object(
            'id', t.id,
            'payment_reference', p.payment_reference,
            'transaction_reference', p.transaction_reference,
            'enrollment_reference', e.enrollment_reference,
            'cohort_name', h.name,
            'course_title', c.title,
            'customer_name', CASE WHEN private.can_view_customer(cu.id) THEN COALESCE(cu.organisation_name, cu.full_name) ELSE NULL END,
            'learner_name', CASE WHEN private.can_view_customer(cu.id) THEN CASE WHEN private.can_view_customer_full(cu.id) THEN COALESCE(CASE WHEN private.can_view_customer(ic.id) THEN COALESCE(ic.organisation_name, ic.full_name) ELSE NULL END, pt.participant_name, CASE WHEN private.can_view_customer(cu.id) THEN COALESCE(cu.organisation_name, cu.full_name) ELSE NULL END) ELSE CASE WHEN private.can_view_customer(cu.id) THEN COALESCE(cu.organisation_name, cu.full_name) ELSE NULL END END ELSE NULL END,
            'currency', p.currency,

            'payment_id', t.payment_id,
            'enrollment_id', t.enrollment_id,
            'allocation_type', t.allocation_type,
            'original_allocation_id', t.original_allocation_id,
            'allocated_amount', t.allocated_amount::text,
            'created_at', t.created_at
        ) AS item, row_number() OVER (ORDER BY t.created_at DESC, t.id) AS ordinal
        FROM public.academy_payment_allocations t LEFT JOIN public.academy_payments p ON p.id = t.payment_id LEFT JOIN public.course_enrollments e ON e.id = t.enrollment_id LEFT JOIN public.course_cohorts h ON h.id = e.cohort_id LEFT JOIN public.courses c ON c.id = h.course_id LEFT JOIN public.customers cu ON cu.id = e.customer_id LEFT JOIN public.academy_participants pt ON pt.id = e.participant_id LEFT JOIN public.customers ic ON ic.id = pt.individual_customer_id
        WHERE (p_id IS NULL OR t.id = p_id)
        ORDER BY t.created_at DESC, t.id LIMIT p_limit OFFSET p_offset) q;
    RETURN v_result;
END; $$;

REVOKE ALL ON FUNCTION public.list_academy_allocations(uuid, integer, integer) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;

GRANT EXECUTE ON FUNCTION public.list_academy_allocations(uuid, integer, integer) TO authenticated;

COMMIT;
