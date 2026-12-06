BEGIN;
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
        FROM public.course_cohorts t
        WHERE (p_id IS NULL OR t.id = p_id)
        ORDER BY t.created_at DESC, t.id LIMIT p_limit OFFSET p_offset) q;
    RETURN v_result;
END; $$;

COMMIT;
