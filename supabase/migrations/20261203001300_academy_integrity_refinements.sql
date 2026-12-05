BEGIN;
-- Acquire shared locks before row locks on Academy writes.
CREATE FUNCTION private.lock_academy_statement() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  PERFORM private.lock_academy_integrity();
  RETURN NULL;
END; $$;
REVOKE ALL ON FUNCTION private.lock_academy_statement() FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['course_categories','courses','course_cohorts','academy_participants','course_registrations','course_enrollments','academy_payments','academy_payment_allocations'] LOOP
    EXECUTE format('CREATE TRIGGER academy_00_statement_lock BEFORE INSERT OR UPDATE OR DELETE ON public.%I FOR EACH STATEMENT EXECUTE FUNCTION private.lock_academy_statement()', t);
  END LOOP;
END; $$;
ALTER FUNCTION private.academy_net_payment(uuid) VOLATILE;
ALTER FUNCTION private.academy_net_allocated(uuid) VOLATILE;
ALTER FUNCTION private.academy_enrollment_net_paid(uuid) VOLATILE;
ALTER FUNCTION private.academy_payment_shortfall(uuid) VOLATILE;
ALTER FUNCTION private.academy_occupied_seats(uuid,timestamptz) VOLATILE;
-- Each immutable allocation has its own retry identifier.
ALTER TABLE public.academy_payment_allocations ADD COLUMN submission_id uuid NOT NULL DEFAULT gen_random_uuid();
ALTER TABLE public.academy_payment_allocations ADD CONSTRAINT academy_allocations_submission_unique UNIQUE (submission_id);
DROP INDEX public.academy_allocations_payment_enrollment_uidx;
CREATE INDEX academy_allocations_payment_enrollment_idx ON public.academy_payment_allocations(payment_id,enrollment_id) WHERE allocation_type='allocation';
CREATE OR REPLACE FUNCTION private.enforce_academy_capacity() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_capacity integer; v_occupied bigint; v_now timestamptz;
BEGIN
  PERFORM private.lock_academy_integrity();
  IF TG_OP='UPDATE' THEN
    IF NEW.cohort_id IS DISTINCT FROM OLD.cohort_id THEN
      RAISE EXCEPTION 'Enrolment cohort cannot change.' USING ERRCODE='23514';
    END IF;
  END IF;
  SELECT capacity INTO v_capacity FROM public.course_cohorts WHERE id=NEW.cohort_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Cohort not found.' USING ERRCODE='23503'; END IF;
  v_now := clock_timestamp();
  IF NEW.status IN ('confirmed','in_progress','completed') OR
     (NEW.status='pending_confirmation' AND NEW.reserved_at IS NOT NULL AND NEW.reservation_released_at IS NULL AND NEW.reservation_expires_at>v_now) THEN
    SELECT count(*) INTO v_occupied FROM public.course_enrollments e
    WHERE e.cohort_id=NEW.cohort_id AND e.id<>NEW.id AND
      (e.status IN ('confirmed','in_progress','completed') OR
       (e.status='pending_confirmation' AND e.reserved_at IS NOT NULL AND e.reservation_released_at IS NULL AND e.reservation_expires_at>v_now));
    IF v_occupied>=v_capacity THEN RAISE EXCEPTION 'The cohort has no available seats.' USING ERRCODE='23514'; END IF;
  END IF;
  RETURN NEW;
END; $$;
CREATE OR REPLACE FUNCTION private.enforce_academy_capacity_reduction() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  PERFORM private.lock_academy_integrity();
  IF NEW.capacity<OLD.capacity AND NEW.capacity<private.academy_occupied_seats(OLD.id,clock_timestamp()) THEN
    RAISE EXCEPTION 'Capacity cannot be reduced below occupied seats.' USING ERRCODE='23514';
  END IF;
  RETURN NEW;
END; $$;
REVOKE ALL ON FUNCTION private.enforce_academy_capacity(), private.enforce_academy_capacity_reduction() FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
COMMIT;
