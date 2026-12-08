BEGIN;
CREATE FUNCTION public.list_public_academy_catalogue()
RETURNS TABLE (cohort_id uuid, course_slug text, course_title text, category_name text, short_description text, difficulty_level text, cohort_name text, delivery_mode text, start_date date, end_date date, fee numeric, currency text, instalments_allowed boolean, minimum_initial_payment numeric, registration_closes_at timestamptz)
LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $$
 SELECT h.id,c.slug,c.title,k.name,c.short_description,c.difficulty_level,h.name,h.delivery_mode,h.start_date,h.end_date,h.fee,h.currency,h.instalments_allowed,h.minimum_initial_payment,h.registration_closes_at
 FROM public.course_cohorts h JOIN public.courses c ON c.id=h.course_id JOIN public.course_categories k ON k.id=c.category_id
 WHERE k.is_active AND c.status='published' AND h.audience_type='public' AND h.status='registration_open'
 AND h.registration_opens_at <= statement_timestamp() AND h.registration_closes_at > statement_timestamp()
 AND private.academy_occupied_seats(h.id,statement_timestamp()) < h.capacity
 ORDER BY k.display_order,c.title,h.start_date,h.id;
$$;
REVOKE ALL ON FUNCTION public.list_public_academy_catalogue() FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.list_public_academy_catalogue() TO anon, authenticated;
COMMIT;
