BEGIN;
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
        FROM public.course_enrollments t
        WHERE (p_id IS NULL OR t.id = p_id)
        ORDER BY t.created_at DESC, t.id LIMIT p_limit OFFSET p_offset) q;
    RETURN v_result;
END; $$;
REVOKE ALL ON FUNCTION public.list_academy_enrollments(uuid, integer, integer) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.list_academy_enrollments(uuid, integer, integer) TO authenticated;
COMMIT;
