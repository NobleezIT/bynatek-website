BEGIN;

-- The workflow guard keeps normal enrolment edits behind the existing
-- permission. Only the allocation trigger may confirm on a verifier's behalf.
CREATE OR REPLACE FUNCTION private.enforce_academy_workflow() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_cohort public.course_cohorts%ROWTYPE; v_now timestamptz := clock_timestamp(); v_changed boolean; v_actor uuid := auth.uid();
BEGIN
  IF TG_TABLE_NAME='course_enrollments' THEN
    IF TG_OP = 'UPDATE' AND pg_trigger_depth() > 1
        AND OLD.status = 'pending_confirmation' AND NEW.status = 'confirmed'
        AND private.has_academy_permission('academy.payments.verify')
    THEN
        IF NEW.confirmed_by IS DISTINCT FROM v_actor THEN
            RAISE EXCEPTION 'Invalid confirmation actor.' USING ERRCODE='42501';
        END IF;
    ELSE
        PERFORM private.require_academy_permission('academy.enrollments.manage');
    END IF;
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

CREATE OR REPLACE FUNCTION private.enforce_academy_enrollment_integrity()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$

DECLARE
    v_registration public.course_registrations%ROWTYPE;
    v_cohort public.course_cohorts%ROWTYPE;
    v_participant public.academy_participants%ROWTYPE;
    v_net_paid NUMERIC;

BEGIN

    PERFORM private.lock_academy_integrity();

    IF TG_OP = 'INSERT' THEN

        IF NEW.status <> 'pending_confirmation' THEN
            RAISE EXCEPTION
                'New enrolments must await confirmation.'
                USING ERRCODE = '23514';
        END IF;

        SELECT *
        INTO v_registration
        FROM public.course_registrations
        WHERE id = NEW.registration_id;

        IF NOT FOUND
            OR v_registration.status <> 'approved'
            OR v_registration.customer_id IS DISTINCT FROM
                NEW.customer_id
            OR v_registration.participant_id IS DISTINCT FROM
                NEW.participant_id
            OR v_registration.cohort_id IS DISTINCT FROM
                NEW.cohort_id
        THEN
            RAISE EXCEPTION
                'Enrolment requires a matching approved registration.'
                USING ERRCODE = '23514';
        END IF;

        PERFORM private.require_academy_customer(
            NEW.customer_id
        );

        SELECT *
        INTO v_cohort
        FROM public.course_cohorts
        WHERE id = NEW.cohort_id;

        IF NEW.original_fee IS DISTINCT FROM v_cohort.fee THEN
            RAISE EXCEPTION
                'The original enrolment fee must match the cohort fee.'
                USING ERRCODE = '23514';
        END IF;

        IF NEW.instalments_allowed
            AND NOT v_cohort.instalments_allowed
        THEN
            RAISE EXCEPTION
                'This cohort does not permit instalments.'
                USING ERRCODE = '23514';
        END IF;

        IF NEW.discount_amount > 0 THEN

            PERFORM private.require_academy_super_admin();

            IF NEW.discount_approved_by IS DISTINCT FROM
                auth.uid()
            THEN
                RAISE EXCEPTION
                    'Discount approval must identify the authorised administrator.'
                    USING ERRCODE = '42501';
            END IF;

        END IF;

    ELSE

        IF (
            to_jsonb(NEW) - ARRAY[
                'status',
                'confirmed_at',
                'confirmed_by',
                'started_at',
                'started_by',
                'completed_at',
                'completed_by',
                'withdrawn_at',
                'withdrawn_by',
                'withdrawal_reason',
                'cancelled_at',
                'cancelled_by',
                'cancellation_reason',
                'reserved_at',
                'reservation_expires_at',
                'reserved_by',
                'reservation_released_at',
                'reservation_released_by',
                'reservation_release_reason',
                'updated_at'
            ]
        ) IS DISTINCT FROM (
            to_jsonb(OLD) - ARRAY[
                'status',
                'confirmed_at',
                'confirmed_by',
                'started_at',
                'started_by',
                'completed_at',
                'completed_by',
                'withdrawn_at',
                'withdrawn_by',
                'withdrawal_reason',
                'cancelled_at',
                'cancelled_by',
                'cancellation_reason',
                'reserved_at',
                'reservation_expires_at',
                'reserved_by',
                'reservation_released_at',
                'reservation_released_by',
                'reservation_release_reason',
                'updated_at'
            ]
        ) THEN
            RAISE EXCEPTION
                'Enrolment identity and agreed fee snapshots cannot be modified.'
                USING ERRCODE = '23514';
        END IF;

        IF OLD.status IN (
            'completed',
            'withdrawn',
            'cancelled'
        ) THEN
            RAISE EXCEPTION
                'Finalised enrolments cannot be modified.'
                USING ERRCODE = '23514';
        END IF;

        IF OLD.confirmed_at IS NOT NULL AND (
            NEW.confirmed_at IS DISTINCT FROM OLD.confirmed_at
            OR NEW.confirmed_by IS DISTINCT FROM OLD.confirmed_by
        ) THEN
            RAISE EXCEPTION
                'Original confirmation evidence cannot be modified.'
                USING ERRCODE = '23514';
        END IF;

        IF OLD.started_at IS NOT NULL AND (
            NEW.started_at IS DISTINCT FROM OLD.started_at
            OR NEW.started_by IS DISTINCT FROM OLD.started_by
        ) THEN
            RAISE EXCEPTION
                'Original commencement evidence cannot be modified.'
                USING ERRCODE = '23514';
        END IF;

        IF NEW.status IS DISTINCT FROM OLD.status THEN

            IF NOT (pg_trigger_depth() > 1
                AND OLD.status = 'pending_confirmation' AND NEW.status = 'confirmed'
                AND private.has_academy_permission('academy.payments.verify'))
            THEN
                PERFORM private.require_academy_permission('academy.enrollments.manage');
            END IF;

            IF NOT (
                (
                    OLD.status = 'pending_confirmation'
                    AND NEW.status IN (
                        'confirmed',
                        'cancelled'
                    )
                )
                OR (
                    OLD.status = 'confirmed'
                    AND NEW.status IN (
                        'in_progress',
                        'withdrawn',
                        'cancelled'
                    )
                )
                OR (
                    OLD.status = 'in_progress'
                    AND NEW.status IN (
                        'completed',
                        'withdrawn',
                        'cancelled'
                    )
                )
            ) THEN
                RAISE EXCEPTION
                    'Invalid enrolment status transition.'
                    USING ERRCODE = '23514';
            END IF;

            IF NEW.status = 'confirmed' THEN

                PERFORM private.require_academy_customer(
                    NEW.customer_id
                );

                SELECT *
                INTO v_participant
                FROM public.academy_participants
                WHERE id = NEW.participant_id;

                IF v_participant.is_active IS DISTINCT FROM true
                THEN
                    RAISE EXCEPTION
                        'Inactive participants cannot be confirmed.'
                        USING ERRCODE = '23514';
                END IF;

                SELECT *
                INTO v_cohort
                FROM public.course_cohorts
                WHERE id = NEW.cohort_id;

                IF v_cohort.status NOT IN (
                    'registration_open',
                    'registration_closed'
                ) THEN
                    RAISE EXCEPTION
                        'The cohort is not accepting enrolment confirmations.'
                        USING ERRCODE = '23514';
                END IF;

                v_net_paid :=
                    private.academy_enrollment_net_paid(NEW.id);

                IF v_net_paid < NEW.required_initial_payment THEN
                    RAISE EXCEPTION
                        'The verified initial payment requirement has not been met.'
                        USING ERRCODE = '23514';
                END IF;

                IF NEW.confirmed_by IS DISTINCT FROM auth.uid()
                THEN
                    RAISE EXCEPTION
                        'Invalid confirmation actor.'
                        USING ERRCODE = '42501';
                END IF;

            END IF;

        END IF;

    END IF;

    -- A new or extended reservation requires an
    -- eligible customer and an available cohort.

    IF NEW.status = 'pending_confirmation'
        AND NEW.reservation_expires_at > clock_timestamp()
        AND NEW.reservation_released_at IS NULL
    THEN

        PERFORM private.require_academy_customer(
            NEW.customer_id
        );

        IF NOT EXISTS (
            SELECT 1
            FROM public.course_cohorts co
            WHERE co.id = NEW.cohort_id
                AND co.status IN (
                    'registration_open',
                    'registration_closed'
                )
        ) THEN
            RAISE EXCEPTION
                'Reservations are unavailable for this cohort.'
                USING ERRCODE = '23514';
        END IF;

    END IF;

    RETURN NEW;

END;
$function$;

CREATE FUNCTION private.confirm_eligible_academy_enrollment(p_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    enrollment public.course_enrollments%ROWTYPE;
    cohort public.course_cohorts%ROWTYPE;
    checked_at timestamptz;
BEGIN
    PERFORM private.lock_academy_integrity();

    SELECT * INTO enrollment FROM public.course_enrollments
    WHERE id = p_id AND status = 'pending_confirmation';
    IF NOT FOUND THEN RETURN; END IF;

    SELECT * INTO STRICT cohort FROM public.course_cohorts WHERE id = enrollment.cohort_id;
    IF cohort.status NOT IN ('registration_open', 'registration_closed')
        OR NOT private.is_academy_customer_eligible(enrollment.customer_id)
        OR NOT EXISTS (
            SELECT 1 FROM public.academy_participants
            WHERE id = enrollment.participant_id AND is_active
        )
        OR private.academy_enrollment_net_paid(enrollment.id) < enrollment.required_initial_payment
    THEN
        RETURN;
    END IF;

    checked_at := clock_timestamp();
    IF private.academy_occupied_seats(cohort.id, checked_at) >= cohort.capacity
        AND NOT coalesce(enrollment.reservation_released_at IS NULL
            AND enrollment.reservation_expires_at > checked_at, false)
    THEN
        RETURN;
    END IF;

    UPDATE public.course_enrollments
    SET status = 'confirmed', confirmed_at = checked_at, confirmed_by = auth.uid()
    WHERE id = p_id;
    INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, details)
    VALUES (auth.uid(), 'ACADEMY_ENROLLMENT_CONFIRMED', 'course_enrollment', p_id,
        jsonb_build_object('module', 'academy', 'method', 'automatic_eligibility'));
END;
$$;

CREATE FUNCTION private.apply_academy_enrollment_automation()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    cohort public.course_cohorts%ROWTYPE;
BEGIN
    IF TG_TABLE_NAME = 'academy_payment_allocations' THEN
        PERFORM private.confirm_eligible_academy_enrollment(NEW.enrollment_id);
    ELSIF TG_TABLE_NAME = 'course_enrollments' THEN
        PERFORM private.confirm_eligible_academy_enrollment(NEW.id);
    ELSE
        -- Free approved registrations can enrol without a payment action.
        -- Paid registrations keep the option of a custom agreement before allocation.
        SELECT * INTO STRICT cohort FROM public.course_cohorts WHERE id = NEW.cohort_id;
        IF cohort.fee = 0
            AND cohort.status IN ('registration_open', 'registration_closed')
            AND NOT EXISTS (
                SELECT 1 FROM public.course_enrollments
                WHERE registration_id = NEW.id OR (
                    participant_id = NEW.participant_id AND cohort_id = NEW.cohort_id
                    AND status IN ('pending_confirmation', 'confirmed', 'in_progress', 'completed')
                )
            )
        THEN
            PERFORM public.create_academy_enrollment(NEW.id, 0, NULL, false, NULL);
        END IF;
    END IF;
    RETURN NULL;
END;
$$;

CREATE TRIGGER academy_auto_confirm_after_allocation
AFTER INSERT ON public.academy_payment_allocations
FOR EACH ROW WHEN (NEW.allocation_type = 'allocation')
EXECUTE FUNCTION private.apply_academy_enrollment_automation();

CREATE TRIGGER academy_auto_confirm_zero_initial_payment
AFTER INSERT ON public.course_enrollments
FOR EACH ROW WHEN (NEW.required_initial_payment = 0)
EXECUTE FUNCTION private.apply_academy_enrollment_automation();

CREATE TRIGGER academy_auto_enrol_free_registration
AFTER UPDATE OF status ON public.course_registrations
FOR EACH ROW WHEN (NEW.status = 'approved' AND OLD.status IS DISTINCT FROM NEW.status)
EXECUTE FUNCTION private.apply_academy_enrollment_automation();

CREATE FUNCTION private.enforce_academy_independent_verification()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    IF OLD.transaction_type = 'payment' AND NEW.verification_status = 'verified'
        AND OLD.verification_status IS DISTINCT FROM NEW.verification_status
        AND OLD.recorded_by = auth.uid() AND NOT private.is_super_admin()
    THEN
        RAISE EXCEPTION 'This payment requires an independent verifier.' USING ERRCODE = '42501';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER academy_independent_payment_verification
BEFORE UPDATE OF verification_status ON public.academy_payments
FOR EACH ROW EXECUTE FUNCTION private.enforce_academy_independent_verification();

CREATE FUNCTION public.confirm_and_allocate_academy_payment(
    p_submission_id uuid,
    p_payment_id uuid,
    p_expected_updated_at timestamptz,
    p_registration_id uuid,
    p_amount numeric,
    p_verification_notes text
)
RETURNS uuid
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    payment public.academy_payments%ROWTYPE;
    registration public.course_registrations%ROWTYPE;
    cohort public.course_cohorts%ROWTYPE;
    allocation public.academy_payment_allocations%ROWTYPE;
    enrollment_id uuid;
    notes text := nullif(btrim(p_verification_notes), '');
BEGIN
    PERFORM private.require_academy_super_admin();
    PERFORM private.lock_academy_integrity();

    IF p_submission_id IS NULL OR p_payment_id IS NULL OR p_registration_id IS NULL
        OR p_amount IS NULL OR p_amount <= 0 OR p_amount >= 1000000000000
        OR p_amount <> round(p_amount, 2) OR notes IS NULL OR char_length(notes) > 2000
    THEN
        RAISE EXCEPTION 'Invalid confirmation or allocation details.' USING ERRCODE = '22023';
    END IF;

    SELECT * INTO STRICT payment FROM public.academy_payments WHERE id = p_payment_id FOR UPDATE;
    SELECT * INTO allocation FROM public.academy_payment_allocations WHERE submission_id = p_submission_id;

    IF FOUND THEN
        IF allocation.payment_id = payment.id AND allocation.allocated_by = auth.uid()
            AND allocation.allocation_type = 'allocation' AND allocation.allocated_amount = p_amount
            AND allocation.allocation_notes = 'Combined confirmation and allocation'
            AND payment.verification_status = 'verified'
            AND payment.verified_by = auth.uid() AND payment.verification_notes = notes
            AND EXISTS (
                SELECT 1 FROM public.course_enrollments
                WHERE id = allocation.enrollment_id AND registration_id = p_registration_id
            )
        THEN
            RETURN allocation.id;
        END IF;
        RAISE EXCEPTION 'Allocation submission key has already been used.' USING ERRCODE = '40001';
    END IF;

    IF p_expected_updated_at IS NULL OR payment.updated_at IS DISTINCT FROM p_expected_updated_at THEN
        RAISE EXCEPTION 'Payment changed; reload.' USING ERRCODE = '40001';
    END IF;

    SELECT * INTO STRICT registration FROM public.course_registrations WHERE id = p_registration_id;
    IF registration.status <> 'approved' OR registration.customer_id IS DISTINCT FROM payment.customer_id THEN
        RAISE EXCEPTION 'An approved registration for this customer is required.' USING ERRCODE = '23514';
    END IF;

    SELECT id INTO enrollment_id FROM public.course_enrollments WHERE registration_id = registration.id;
    IF NOT FOUND THEN
        SELECT * INTO STRICT cohort FROM public.course_cohorts WHERE id = registration.cohort_id;
        enrollment_id := public.create_academy_enrollment(
            registration.id, 0, NULL, cohort.instalments_allowed,
            CASE WHEN cohort.instalments_allowed THEN cohort.minimum_initial_payment ELSE NULL END
        );
    END IF;

    PERFORM public.verify_academy_payment(payment.id, payment.updated_at, 'verified', notes);
    RETURN public.allocate_academy_payment(
        p_submission_id, payment.id, enrollment_id, p_amount, 'Combined confirmation and allocation'
    );
END;
$$;

REVOKE ALL ON FUNCTION private.confirm_eligible_academy_enrollment(uuid),
    private.apply_academy_enrollment_automation(),
    private.enforce_academy_independent_verification()
FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;

REVOKE ALL ON FUNCTION public.confirm_and_allocate_academy_payment(uuid, uuid, timestamptz, uuid, numeric, text)
FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.confirm_and_allocate_academy_payment(uuid, uuid, timestamptz, uuid, numeric, text)
TO authenticated;

COMMIT;
