
BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- STEP 21.4.3 - RESERVATIONS AND CAPACITY
-- =====================================================

-- 1. Cohort reservation configuration

ALTER TABLE public.course_cohorts
    ADD COLUMN reservation_duration_hours INTEGER
        NOT NULL DEFAULT 48;

ALTER TABLE public.course_cohorts
    ADD CONSTRAINT course_cohorts_reservation_duration_valid
        CHECK (reservation_duration_hours > 0);


-- 2. Enrolment reservation information

ALTER TABLE public.course_enrollments

    ADD COLUMN reserved_at TIMESTAMPTZ,

    ADD COLUMN reservation_expires_at TIMESTAMPTZ,

    ADD COLUMN reserved_by UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    ADD COLUMN reservation_released_at TIMESTAMPTZ,

    ADD COLUMN reservation_released_by UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    ADD COLUMN reservation_release_reason TEXT;


ALTER TABLE public.course_enrollments

    ADD CONSTRAINT course_enrollments_reservation_valid
        CHECK (
            (
                reserved_at IS NULL
                AND reservation_expires_at IS NULL
                AND reserved_by IS NULL
            )
            OR (
                reserved_at IS NOT NULL
                AND reservation_expires_at IS NOT NULL
                AND reserved_by IS NOT NULL
                AND reservation_expires_at > reserved_at
                AND reserved_at >= created_at
            )
        ),

    ADD CONSTRAINT course_enrollments_reservation_release_valid
        CHECK (
            (
                reservation_released_at IS NULL
                AND reservation_released_by IS NULL
                AND reservation_release_reason IS NULL
            )
            OR (
                reservation_released_at IS NOT NULL
                AND reservation_released_by IS NOT NULL
                AND reservation_release_reason IS NOT NULL
                AND reserved_at IS NOT NULL
                AND reservation_released_at >= reserved_at
                AND char_length(
                    btrim(reservation_release_reason)
                ) BETWEEN 1 AND 2000
            )
        );


-- 3. Capacity lookup indexes

CREATE INDEX course_enrollments_reservation_idx
    ON public.course_enrollments(
        cohort_id,
        reservation_expires_at
    )
    WHERE status = 'pending_confirmation'
        AND reservation_expires_at IS NOT NULL
        AND reservation_released_at IS NULL;

CREATE INDEX course_enrollments_reserved_by_idx
    ON public.course_enrollments(reserved_by);

CREATE INDEX course_enrollments_released_by_idx
    ON public.course_enrollments(
        reservation_released_by
    );


-- 4. Private capacity calculation

CREATE FUNCTION private.academy_occupied_seats(
    p_cohort_id UUID,
    p_as_of TIMESTAMPTZ
)
RETURNS BIGINT
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = ''
AS $function$

    SELECT count(*)
    FROM public.course_enrollments AS e
    WHERE e.cohort_id = p_cohort_id
        AND (
            e.status IN (
                'confirmed',
                'in_progress',
                'completed'
            )
            OR (
                e.status = 'pending_confirmation'
                AND e.reserved_at IS NOT NULL
                AND e.reservation_released_at IS NULL
                AND e.reservation_expires_at > p_as_of
            )
        );

$function$;

REVOKE ALL
    ON FUNCTION private.academy_occupied_seats(
        UUID,
        TIMESTAMPTZ
    )
    FROM PUBLIC, anon, authenticated,
         service_role, bynatek_enquiry_gateway;


-- 5. Database-level enrolment capacity protection

CREATE FUNCTION private.enforce_academy_capacity()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$

DECLARE
    v_capacity INTEGER;
    v_occupied BIGINT;
    v_now TIMESTAMPTZ;
    v_consumes_seat BOOLEAN;

BEGIN

    -- Enrolments cannot be moved between cohorts.
    -- A controlled cancellation and new registration
    -- must be used instead.

    IF TG_OP = 'UPDATE' THEN
        IF NEW.cohort_id IS DISTINCT FROM OLD.cohort_id THEN
            RAISE EXCEPTION
                'An enrolment cannot be moved to another cohort.'
                USING ERRCODE = '23514';
        END IF;
    END IF;

    -- Serialize capacity-changing operations for
    -- the same cohort by updating its parent row.
    -- The row update also creates a write conflict
    -- under stronger transaction isolation levels.

    UPDATE public.course_cohorts
    SET capacity = capacity
    WHERE id = NEW.cohort_id
    RETURNING capacity INTO v_capacity;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'The selected cohort does not exist.'
            USING ERRCODE = '23503';
    END IF;

    v_now := clock_timestamp();

    v_consumes_seat :=
        NEW.status IN (
            'confirmed',
            'in_progress',
            'completed'
        )
        OR (
            NEW.status = 'pending_confirmation'
            AND NEW.reserved_at IS NOT NULL
            AND NEW.reservation_released_at IS NULL
            AND NEW.reservation_expires_at > v_now
        );

    IF NOT v_consumes_seat THEN
        RETURN NEW;
    END IF;

    SELECT count(*)
    INTO v_occupied
    FROM public.course_enrollments AS e
    WHERE e.cohort_id = NEW.cohort_id
        AND e.id <> NEW.id
        AND (
            e.status IN (
                'confirmed',
                'in_progress',
                'completed'
            )
            OR (
                e.status = 'pending_confirmation'
                AND e.reserved_at IS NOT NULL
                AND e.reservation_released_at IS NULL
                AND e.reservation_expires_at > v_now
            )
        );

    IF v_occupied >= v_capacity THEN
        RAISE EXCEPTION
            'The cohort has no available seats.'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;

END;

$function$;

REVOKE ALL
    ON FUNCTION private.enforce_academy_capacity()
    FROM PUBLIC, anon, authenticated,
         service_role, bynatek_enquiry_gateway;

CREATE TRIGGER course_enrollments_capacity_guard
    BEFORE INSERT OR UPDATE OF
        cohort_id,
        status,
        reserved_at,
        reservation_expires_at,
        reservation_released_at
    ON public.course_enrollments
    FOR EACH ROW
    EXECUTE FUNCTION private.enforce_academy_capacity();


-- 6. Prevent capacity reductions below occupied seats

CREATE FUNCTION private.enforce_academy_capacity_reduction()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$

DECLARE
    v_occupied BIGINT;

BEGIN

    IF NEW.capacity >= OLD.capacity THEN
        RETURN NEW;
    END IF;

    v_occupied :=
        private.academy_occupied_seats(
            OLD.id,
            clock_timestamp()
        );

    IF NEW.capacity < v_occupied THEN
        RAISE EXCEPTION
            'Capacity cannot be reduced below occupied seats.'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;

END;

$function$;

REVOKE ALL
    ON FUNCTION private.enforce_academy_capacity_reduction()
    FROM PUBLIC, anon, authenticated,
         service_role, bynatek_enquiry_gateway;

CREATE TRIGGER course_cohorts_capacity_reduction_guard
    BEFORE UPDATE OF capacity
    ON public.course_cohorts
    FOR EACH ROW
    EXECUTE FUNCTION
        private.enforce_academy_capacity_reduction();


-- 7. Documentation

COMMENT ON COLUMN public.course_cohorts.reservation_duration_hours IS
    'Default reservation validity in hours for this cohort.';

COMMENT ON COLUMN public.course_enrollments.reservation_expires_at IS
    'Expiry of the current reservation. Expiry alone does not cancel an enrolment.';

COMMENT ON FUNCTION private.academy_occupied_seats(
    UUID,
    TIMESTAMPTZ
) IS
    'Counts confirmed, in-progress, completed and unexpired reserved seats.';

COMMIT;
