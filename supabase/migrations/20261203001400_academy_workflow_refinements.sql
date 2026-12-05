BEGIN;
CREATE FUNCTION private.enforce_academy_workflow() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_cohort public.course_cohorts%ROWTYPE; v_now timestamptz := clock_timestamp(); v_changed boolean; v_actor uuid := auth.uid();
BEGIN
  IF TG_TABLE_NAME='course_enrollments' THEN
    PERFORM private.require_academy_permission('academy.enrollments.manage');
    SELECT * INTO STRICT v_cohort FROM public.course_cohorts WHERE id=NEW.cohort_id;
    IF TG_OP='INSERT' THEN
      IF NEW.created_by IS DISTINCT FROM v_actor THEN RAISE EXCEPTION 'Invalid enrolment creator.' USING ERRCODE='42501'; END IF;
      IF NEW.instalments_allowed AND NEW.required_initial_payment < least(v_cohort.minimum_initial_payment,NEW.agreed_fee) THEN
        RAISE EXCEPTION 'Initial payment is below cohort minimum.' USING ERRCODE='23514';
      END IF;
      IF NEW.instalments_allowed AND NEW.payment_deadline IS DISTINCT FROM v_cohort.payment_deadline THEN
        RAISE EXCEPTION 'Payment deadline must match cohort terms.' USING ERRCODE='23514';
      END IF;
      v_changed := NEW.reserved_at IS NOT NULL;
      IF NEW.reservation_released_at IS NOT NULL THEN RAISE EXCEPTION 'New reservation cannot already be released.' USING ERRCODE='23514'; END IF;
    ELSE
      v_changed := ROW(NEW.reserved_at,NEW.reservation_expires_at,NEW.reserved_by,NEW.reservation_released_at,NEW.reservation_released_by,NEW.reservation_release_reason) IS DISTINCT FROM ROW(OLD.reserved_at,OLD.reservation_expires_at,OLD.reserved_by,OLD.reservation_released_at,OLD.reservation_released_by,OLD.reservation_release_reason);
      IF NEW.status IS DISTINCT FROM OLD.status THEN
        IF (NEW.status='in_progress' AND NEW.started_by IS DISTINCT FROM v_actor) OR (NEW.status='completed' AND NEW.completed_by IS DISTINCT FROM v_actor) OR (NEW.status='withdrawn' AND NEW.withdrawn_by IS DISTINCT FROM v_actor) OR (NEW.status='cancelled' AND NEW.cancelled_by IS DISTINCT FROM v_actor) THEN
          RAISE EXCEPTION 'Invalid enrolment transition actor.' USING ERRCODE='42501';
        END IF;
      END IF;
      IF v_changed AND NEW.reservation_released_at IS NOT NULL THEN
        IF OLD.reserved_at IS NULL OR OLD.reservation_released_at IS NOT NULL OR NEW.reservation_released_by IS DISTINCT FROM v_actor OR ROW(NEW.reserved_at,NEW.reservation_expires_at,NEW.reserved_by) IS DISTINCT FROM ROW(OLD.reserved_at,OLD.reservation_expires_at,OLD.reserved_by) OR NEW.reservation_released_at>v_now THEN
          RAISE EXCEPTION 'Invalid reservation release.' USING ERRCODE='23514';
        END IF;
      END IF;
      IF v_changed AND NEW.reserved_at IS NULL THEN RAISE EXCEPTION 'Reservation evidence cannot be erased.' USING ERRCODE='23514'; END IF;
    END IF;
    IF v_changed AND NEW.reservation_released_at IS NULL THEN
      IF NEW.status<>'pending_confirmation' OR NEW.reserved_by IS DISTINCT FROM v_actor OR NEW.reserved_at>v_now OR NEW.reservation_expires_at<=v_now OR NEW.reservation_expires_at>v_now+make_interval(hours=>v_cohort.reservation_duration_hours) THEN
        RAISE EXCEPTION 'Invalid reservation period or actor.' USING ERRCODE='23514';
      END IF;
      PERFORM private.require_academy_customer(NEW.customer_id);
      IF NOT EXISTS (SELECT 1 FROM public.academy_participants WHERE id=NEW.participant_id AND is_active) THEN RAISE EXCEPTION 'Participant is inactive.' USING ERRCODE='23514'; END IF;
    END IF;
  ELSIF TG_TABLE_NAME='course_registrations' THEN
    IF TG_OP='INSERT' THEN
      IF NEW.source<>'public_form' THEN
        PERFORM private.require_academy_permission('academy.registrations.create');
        IF NEW.created_by IS DISTINCT FROM v_actor THEN RAISE EXCEPTION 'Invalid registration creator.' USING ERRCODE='42501'; END IF;
      END IF;
    ELSE
      PERFORM private.require_academy_permission('academy.registrations.review');
      IF ROW(NEW.reviewed_by,NEW.reviewed_at,NEW.review_notes) IS DISTINCT FROM ROW(OLD.reviewed_by,OLD.reviewed_at,OLD.review_notes) AND NEW.reviewed_by IS DISTINCT FROM v_actor THEN RAISE EXCEPTION 'Invalid reviewer.' USING ERRCODE='42501'; END IF;
      IF NEW.status IN ('approved','rejected') AND NEW.reviewed_by IS DISTINCT FROM v_actor THEN RAISE EXCEPTION 'Invalid final reviewer.' USING ERRCODE='42501'; END IF;
      IF NEW.status='cancelled' AND NEW.cancelled_by IS DISTINCT FROM v_actor THEN RAISE EXCEPTION 'Invalid cancellation actor.' USING ERRCODE='42501'; END IF;
    END IF;
  ELSIF TG_TABLE_NAME='academy_participants' THEN
    PERFORM private.require_academy_permission('academy.enrollments.manage');
    IF TG_OP='INSERT' THEN
      IF NEW.created_by IS DISTINCT FROM v_actor OR NOT NEW.is_active THEN RAISE EXCEPTION 'Invalid participant creation.' USING ERRCODE='42501'; END IF;
    ELSE
      IF NOT NEW.is_active AND ROW(NEW.is_active,NEW.deactivated_by,NEW.deactivated_at,NEW.deactivation_reason) IS DISTINCT FROM ROW(OLD.is_active,OLD.deactivated_by,OLD.deactivated_at,OLD.deactivation_reason) AND NEW.deactivated_by IS DISTINCT FROM v_actor THEN RAISE EXCEPTION 'Invalid deactivation actor.' USING ERRCODE='42501'; END IF;
    END IF;
  ELSIF TG_TABLE_NAME='courses' THEN
    PERFORM private.require_academy_permission('academy.courses.manage');
    IF TG_OP='INSERT' THEN
      IF NEW.created_by IS DISTINCT FROM v_actor THEN RAISE EXCEPTION 'Invalid course creator.' USING ERRCODE='42501'; END IF;
    ELSE
      IF NEW.status='published' AND ROW(NEW.status,NEW.published_by,NEW.published_at) IS DISTINCT FROM ROW(OLD.status,OLD.published_by,OLD.published_at) THEN
        PERFORM private.require_academy_permission('academy.courses.publish');
        IF NEW.published_by IS DISTINCT FROM v_actor THEN RAISE EXCEPTION 'Invalid publisher.' USING ERRCODE='42501'; END IF;
      END IF;
    END IF;
  ELSIF TG_TABLE_NAME='course_cohorts' THEN
    PERFORM private.require_academy_permission('academy.cohorts.manage');
    IF TG_OP='INSERT' THEN
      IF NEW.created_by IS DISTINCT FROM v_actor THEN RAISE EXCEPTION 'Invalid cohort creator.' USING ERRCODE='42501'; END IF;
    ELSE
      IF NEW.status='cancelled' AND NEW.status IS DISTINCT FROM OLD.status AND NEW.cancelled_by IS DISTINCT FROM v_actor THEN RAISE EXCEPTION 'Invalid cohort cancellation actor.' USING ERRCODE='42501'; END IF;
    END IF;
  END IF;
  RETURN NEW;
END; $$;
REVOKE ALL ON FUNCTION private.enforce_academy_workflow() FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['courses','course_cohorts','academy_participants','course_registrations','course_enrollments'] LOOP
    EXECUTE format('CREATE TRIGGER academy_01_workflow_guard BEFORE INSERT OR UPDATE ON public.%I FOR EACH ROW EXECUTE FUNCTION private.enforce_academy_workflow()',t);
  END LOOP;
END; $$;
COMMIT;
