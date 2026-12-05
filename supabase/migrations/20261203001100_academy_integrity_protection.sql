
BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- STEP 21.4.4I - ACADEMY INTEGRITY PROTECTION
-- =====================================================


-- =====================================================
-- SECTION 1: TRANSACTION COORDINATION
-- =====================================================

CREATE FUNCTION private.lock_academy_integrity()
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN

    -- The initial implementation uses READ COMMITTED.
    -- Reject stronger isolation levels until the
    -- concurrency strategy has been separately tested.

    IF current_setting('transaction_isolation')
        <> 'read committed'
    THEN
        RAISE EXCEPTION
            'Academy operations require READ COMMITTED isolation.'
            USING ERRCODE = '25000';
    END IF;

    -- Reuse the existing customer identity lock.

    PERFORM pg_catalog.pg_advisory_xact_lock(
        20261130,
        20
    );

    -- Serialize Academy integrity-sensitive operations.

    PERFORM pg_catalog.pg_advisory_xact_lock(
        20261203,
        21
    );

END;
$function$;


-- =====================================================
-- SECTION 2: FINANCIAL BALANCE HELPERS
-- =====================================================

CREATE FUNCTION private.academy_net_payment(
    p_payment_id UUID
)
RETURNS NUMERIC
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$

    SELECT COALESCE(
        (
            SELECT
                p.amount - COALESCE(
                    (
                        SELECT sum(r.amount)
                        FROM public.academy_payments r
                        WHERE r.original_payment_id = p.id
                            AND r.transaction_type = 'reversal'
                            AND r.verification_status = 'verified'
                    ),
                    0
                )
            FROM public.academy_payments p
            WHERE p.id = p_payment_id
                AND p.transaction_type = 'payment'
                AND p.verification_status = 'verified'
        ),
        0
    );

$function$;


CREATE FUNCTION private.academy_net_allocated(
    p_payment_id UUID
)
RETURNS NUMERIC
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$

    SELECT COALESCE(
        sum(
            CASE
                WHEN a.allocation_type = 'allocation'
                    THEN a.allocated_amount
                ELSE -a.allocated_amount
            END
        ),
        0
    )
    FROM public.academy_payment_allocations a
    JOIN public.academy_payments p
        ON p.id = a.payment_id
    WHERE p.verification_status = 'verified'
        AND (
            p.id = p_payment_id
            OR p.original_payment_id = p_payment_id
        );

$function$;


CREATE FUNCTION private.academy_enrollment_net_paid(
    p_enrollment_id UUID
)
RETURNS NUMERIC
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$

    SELECT COALESCE(
        sum(
            CASE
                WHEN a.allocation_type = 'allocation'
                    THEN a.allocated_amount
                ELSE -a.allocated_amount
            END
        ),
        0
    )
    FROM public.academy_payment_allocations a
    JOIN public.academy_payments p
        ON p.id = a.payment_id
    WHERE a.enrollment_id = p_enrollment_id
        AND p.verification_status = 'verified';

$function$;


CREATE FUNCTION private.academy_payment_shortfall(
    p_enrollment_id UUID
)
RETURNS NUMERIC
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$

    SELECT COALESCE(
        (
            SELECT greatest(
                e.required_initial_payment
                - private.academy_enrollment_net_paid(e.id),
                0
            )
            FROM public.course_enrollments e
            WHERE e.id = p_enrollment_id
        ),
        0
    );

$function$;


-- =====================================================
-- SECTION 3: HISTORICAL RECORD PROTECTION
-- =====================================================

CREATE FUNCTION private.prevent_academy_delete()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN

    RAISE EXCEPTION
        'Academy records cannot be permanently deleted.'
        USING ERRCODE = '23514';

END;
$function$;


CREATE TRIGGER course_categories_delete_guard
    BEFORE DELETE ON public.course_categories
    FOR EACH ROW
    EXECUTE FUNCTION private.prevent_academy_delete();

CREATE TRIGGER courses_delete_guard
    BEFORE DELETE ON public.courses
    FOR EACH ROW
    EXECUTE FUNCTION private.prevent_academy_delete();

CREATE TRIGGER course_cohorts_delete_guard
    BEFORE DELETE ON public.course_cohorts
    FOR EACH ROW
    EXECUTE FUNCTION private.prevent_academy_delete();

CREATE TRIGGER academy_participants_delete_guard
    BEFORE DELETE ON public.academy_participants
    FOR EACH ROW
    EXECUTE FUNCTION private.prevent_academy_delete();

CREATE TRIGGER course_registrations_delete_guard
    BEFORE DELETE ON public.course_registrations
    FOR EACH ROW
    EXECUTE FUNCTION private.prevent_academy_delete();

CREATE TRIGGER course_enrollments_delete_guard
    BEFORE DELETE ON public.course_enrollments
    FOR EACH ROW
    EXECUTE FUNCTION private.prevent_academy_delete();

CREATE TRIGGER academy_payments_delete_guard
    BEFORE DELETE ON public.academy_payments
    FOR EACH ROW
    EXECUTE FUNCTION private.prevent_academy_delete();

CREATE TRIGGER academy_allocations_delete_guard
    BEFORE DELETE ON public.academy_payment_allocations
    FOR EACH ROW
    EXECUTE FUNCTION private.prevent_academy_delete();


-- =====================================================
-- SECTION 4: COURSE LIFECYCLE
-- =====================================================

CREATE FUNCTION private.enforce_academy_course_integrity()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN

    IF TG_OP = 'INSERT' THEN

        IF NEW.status <> 'draft' THEN
            RAISE EXCEPTION
                'New courses must begin in draft status.'
                USING ERRCODE = '23514';
        END IF;

    ELSE

        IF NEW.id IS DISTINCT FROM OLD.id
            OR NEW.created_by IS DISTINCT FROM OLD.created_by
            OR NEW.created_at IS DISTINCT FROM OLD.created_at
        THEN
            RAISE EXCEPTION
                'Original course identity cannot be changed.'
                USING ERRCODE = '23514';
        END IF;

        IF OLD.status = 'archived' THEN
            RAISE EXCEPTION
                'Archived courses cannot be modified.'
                USING ERRCODE = '23514';
        END IF;

        IF NEW.status IS DISTINCT FROM OLD.status THEN

            IF NOT (
                (
                    OLD.status = 'draft'
                    AND NEW.status IN ('published', 'archived')
                )
                OR (
                    OLD.status = 'published'
                    AND NEW.status IN ('draft', 'archived')
                )
            ) THEN
                RAISE EXCEPTION
                    'Invalid course status transition.'
                    USING ERRCODE = '23514';
            END IF;

            IF NEW.status = 'archived' THEN
                PERFORM private.require_academy_super_admin();
            ELSE
                PERFORM private.require_academy_permission(
                    'academy.courses.publish'
                );
            END IF;

        END IF;

    END IF;

    IF NEW.status = 'published' THEN

        IF NOT EXISTS (
            SELECT 1
            FROM public.course_categories c
            WHERE c.id = NEW.category_id
                AND c.is_active = true
        ) THEN
            RAISE EXCEPTION
                'A published course requires an active category.'
                USING ERRCODE = '23514';
        END IF;

    END IF;

    RETURN NEW;

END;
$function$;


CREATE TRIGGER courses_integrity_guard
    BEFORE INSERT OR UPDATE
    ON public.courses
    FOR EACH ROW
    EXECUTE FUNCTION
        private.enforce_academy_course_integrity();


-- =====================================================
-- SECTION 5: COHORT LIFECYCLE
-- =====================================================

CREATE FUNCTION private.enforce_academy_cohort_integrity()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN

    IF TG_OP = 'INSERT' THEN

        IF NEW.status <> 'draft' THEN
            RAISE EXCEPTION
                'New cohorts must begin in draft status.'
                USING ERRCODE = '23514';
        END IF;

    ELSE

        IF NEW.id IS DISTINCT FROM OLD.id
            OR NEW.course_id IS DISTINCT FROM OLD.course_id
            OR NEW.cohort_reference IS DISTINCT FROM
                OLD.cohort_reference
            OR NEW.created_by IS DISTINCT FROM OLD.created_by
            OR NEW.created_at IS DISTINCT FROM OLD.created_at
        THEN
            RAISE EXCEPTION
                'Original cohort identity cannot be changed.'
                USING ERRCODE = '23514';
        END IF;

        -- Permit the existing capacity trigger's
        -- internal no-op parent row update.

        IF (
            to_jsonb(NEW) - 'updated_at'
        ) = (
            to_jsonb(OLD) - 'updated_at'
        ) THEN
            RETURN NEW;
        END IF;

        IF OLD.status IN ('completed', 'cancelled') THEN
            RAISE EXCEPTION
                'Terminal cohorts cannot be modified.'
                USING ERRCODE = '23514';
        END IF;

        IF NEW.status IS DISTINCT FROM OLD.status THEN

            IF NOT (
                (
                    OLD.status = 'draft'
                    AND NEW.status IN ('scheduled', 'cancelled')
                )
                OR (
                    OLD.status = 'scheduled'
                    AND NEW.status IN (
                        'registration_open',
                        'cancelled'
                    )
                )
                OR (
                    OLD.status = 'registration_open'
                    AND NEW.status IN (
                        'registration_closed',
                        'cancelled'
                    )
                )
                OR (
                    OLD.status = 'registration_closed'
                    AND NEW.status IN (
                        'in_progress',
                        'cancelled'
                    )
                )
                OR (
                    OLD.status = 'in_progress'
                    AND NEW.status IN (
                        'completed',
                        'cancelled'
                    )
                )
            ) THEN
                RAISE EXCEPTION
                    'Invalid cohort status transition.'
                    USING ERRCODE = '23514';
            END IF;

        END IF;

    END IF;

    IF NEW.status = 'registration_open'
        AND NEW.audience_type = 'public'
    THEN

        IF NOT EXISTS (
            SELECT 1
            FROM public.courses c
            JOIN public.course_categories cc
                ON cc.id = c.category_id
            WHERE c.id = NEW.course_id
                AND c.status = 'published'
                AND cc.is_active = true
        ) THEN
            RAISE EXCEPTION
                'Public registration requires a published course and active category.'
                USING ERRCODE = '23514';
        END IF;

    END IF;

    RETURN NEW;

END;
$function$;


CREATE TRIGGER course_cohorts_integrity_guard
    BEFORE INSERT OR UPDATE
    ON public.course_cohorts
    FOR EACH ROW
    EXECUTE FUNCTION
        private.enforce_academy_cohort_integrity();


-- =====================================================
-- SECTION 6: PARTICIPANT IDENTITY
-- =====================================================

CREATE FUNCTION private.enforce_academy_participant_integrity()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$

DECLARE
    v_customer_type TEXT;
    v_individual_type TEXT;

BEGIN

    PERFORM private.lock_academy_integrity();

    IF TG_OP = 'UPDATE' THEN

        IF NEW.id IS DISTINCT FROM OLD.id
            OR NEW.participant_reference IS DISTINCT FROM
                OLD.participant_reference
            OR NEW.customer_id IS DISTINCT FROM OLD.customer_id
            OR NEW.individual_customer_id IS DISTINCT FROM
                OLD.individual_customer_id
            OR NEW.participant_type IS DISTINCT FROM
                OLD.participant_type
            OR NEW.created_by IS DISTINCT FROM OLD.created_by
            OR NEW.created_at IS DISTINCT FROM OLD.created_at
        THEN
            RAISE EXCEPTION
                'Participant identity requires controlled reconciliation.'
                USING ERRCODE = '23514';
        END IF;

    END IF;

    IF NEW.is_active THEN

        PERFORM private.require_academy_customer(
            NEW.customer_id
        );

    END IF;

    SELECT c.customer_type
    INTO v_customer_type
    FROM public.customers c
    WHERE c.id = NEW.customer_id;

    IF NEW.participant_type IN (
        'individual',
        'guardian_assisted'
    ) AND v_customer_type IS DISTINCT FROM 'individual'
    THEN
        RAISE EXCEPTION
            'Individual and guardian-assisted participants require an individual customer.'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.participant_type = 'corporate'
        AND v_customer_type IS DISTINCT FROM 'organisation'
    THEN
        RAISE EXCEPTION
            'Corporate participants require an organisation customer.'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.individual_customer_id IS NOT NULL THEN

        SELECT c.customer_type
        INTO v_individual_type
        FROM public.customers c
        WHERE c.id = NEW.individual_customer_id;

        IF v_individual_type IS DISTINCT FROM 'individual' THEN
            RAISE EXCEPTION
                'A linked individual customer must be an individual.'
                USING ERRCODE = '23514';
        END IF;

        IF NEW.is_active AND NOT EXISTS (
            SELECT 1
            FROM public.customers c
            WHERE c.id = NEW.individual_customer_id
                AND c.status IN ('prospect', 'active')
                AND c.merged_into_customer_id IS NULL
        ) THEN
            RAISE EXCEPTION
                'The linked individual customer is not eligible.'
                USING ERRCODE = '23514';
        END IF;

    END IF;

    RETURN NEW;

END;
$function$;


CREATE TRIGGER academy_participants_integrity_guard
    BEFORE INSERT OR UPDATE
    ON public.academy_participants
    FOR EACH ROW
    EXECUTE FUNCTION
        private.enforce_academy_participant_integrity();


-- =====================================================
-- SECTION 7: REGISTRATION AND CONSENT
-- =====================================================

CREATE FUNCTION private.enforce_academy_registration_integrity()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$

DECLARE
    v_participant public.academy_participants%ROWTYPE;
    v_request public.customer_registration_requests%ROWTYPE;

BEGIN

    PERFORM private.lock_academy_integrity();

    IF TG_OP = 'INSERT' THEN

        IF NEW.status <> 'pending' THEN
            RAISE EXCEPTION
                'New registrations must begin as pending.'
                USING ERRCODE = '23514';
        END IF;

        IF NEW.source = 'public_form' THEN

            IF NEW.customer_id IS NOT NULL
                OR NEW.participant_id IS NOT NULL
                OR NEW.customer_registration_request_id IS NOT NULL
                OR NEW.group_registration_id IS NOT NULL
            THEN
                RAISE EXCEPTION
                    'Public registrations cannot assign customer identities.'
                    USING ERRCODE = '23514';
            END IF;

            IF NOT EXISTS (
                SELECT 1
                FROM public.course_cohorts co
                JOIN public.courses c
                    ON c.id = co.course_id
                JOIN public.course_categories cc
                    ON cc.id = c.category_id
                WHERE co.id = NEW.cohort_id
                    AND co.audience_type = 'public'
                    AND co.status = 'registration_open'
                    AND c.status = 'published'
                    AND cc.is_active = true
                    AND co.registration_opens_at <=
                        clock_timestamp()
                    AND co.registration_closes_at >
                        clock_timestamp()
            ) THEN
                RAISE EXCEPTION
                    'Public registration is not available for this cohort.'
                    USING ERRCODE = '23514';
            END IF;

        END IF;

    ELSE

        -- Original submitted information and consent
        -- evidence cannot be overwritten.

        IF (
            to_jsonb(NEW) - ARRAY[
                'customer_id',
                'participant_id',
                'customer_registration_request_id',
                'status',
                'reviewed_by',
                'reviewed_at',
                'review_notes',
                'cancelled_by',
                'cancelled_at',
                'cancellation_reason',
                'updated_at'
            ]
        ) IS DISTINCT FROM (
            to_jsonb(OLD) - ARRAY[
                'customer_id',
                'participant_id',
                'customer_registration_request_id',
                'status',
                'reviewed_by',
                'reviewed_at',
                'review_notes',
                'cancelled_by',
                'cancelled_at',
                'cancellation_reason',
                'updated_at'
            ]
        ) THEN
            RAISE EXCEPTION
                'Original registration and consent evidence cannot be modified.'
                USING ERRCODE = '23514';
        END IF;

        IF OLD.status IN (
            'approved',
            'rejected',
            'cancelled'
        ) THEN
            RAISE EXCEPTION
                'A finalised registration cannot be modified.'
                USING ERRCODE = '23514';
        END IF;

        IF NEW.status IS DISTINCT FROM OLD.status THEN

            IF NOT (
                (
                    OLD.status = 'pending'
                    AND NEW.status IN (
                        'under_review',
                        'cancelled'
                    )
                )
                OR (
                    OLD.status = 'under_review'
                    AND NEW.status IN (
                        'approved',
                        'rejected',
                        'cancelled'
                    )
                )
            ) THEN
                RAISE EXCEPTION
                    'Invalid registration status transition.'
                    USING ERRCODE = '23514';
            END IF;

        END IF;

    END IF;

    IF NEW.privacy_acknowledged_at > clock_timestamp()
        OR NEW.guardian_consent_at > clock_timestamp()
    THEN
        RAISE EXCEPTION
            'Consent timestamps cannot be in the future.'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.participant_id IS NOT NULL THEN

        SELECT *
        INTO v_participant
        FROM public.academy_participants
        WHERE id = NEW.participant_id;

        IF NOT FOUND
            OR v_participant.customer_id IS DISTINCT FROM
                NEW.customer_id
            OR v_participant.participant_type IS DISTINCT FROM
                NEW.registration_type
        THEN
            RAISE EXCEPTION
                'Registration and participant identities do not match.'
                USING ERRCODE = '23514';
        END IF;

    END IF;

    IF NEW.customer_registration_request_id IS NOT NULL THEN

        SELECT *
        INTO v_request
        FROM public.customer_registration_requests
        WHERE id = NEW.customer_registration_request_id;

        IF NOT FOUND
            OR v_request.department IS DISTINCT FROM 'academy'
        THEN
            RAISE EXCEPTION
                'Invalid Academy customer registration request.'
                USING ERRCODE = '23514';
        END IF;

        IF v_request.status = 'approved'
            AND NEW.customer_id IS NOT NULL
            AND v_request.customer_id IS DISTINCT FROM
                NEW.customer_id
        THEN
            RAISE EXCEPTION
                'The approved customer identity does not match.'
                USING ERRCODE = '23514';
        END IF;

        IF NEW.status = 'approved'
            AND (
                v_request.status <> 'approved'
                OR v_request.customer_id IS DISTINCT FROM
                    NEW.customer_id
            )
        THEN
            RAISE EXCEPTION
                'Customer identity approval must be completed first.'
                USING ERRCODE = '23514';
        END IF;

    END IF;

    IF NEW.status = 'approved' THEN

        PERFORM private.require_academy_permission(
            'academy.registrations.review'
        );

        PERFORM private.require_academy_customer(
            NEW.customer_id
        );

        IF v_participant.is_active IS DISTINCT FROM true
            OR v_participant.age_group IS DISTINCT FROM
                NEW.submitted_age_group
        THEN
            RAISE EXCEPTION
                'The participant is inactive or the age group does not match.'
                USING ERRCODE = '23514';
        END IF;

    END IF;

    RETURN NEW;

END;
$function$;


CREATE TRIGGER course_registrations_integrity_guard
    BEFORE INSERT OR UPDATE
    ON public.course_registrations
    FOR EACH ROW
    EXECUTE FUNCTION
        private.enforce_academy_registration_integrity();


-- =====================================================
-- SECTION 8: ENROLMENT INTEGRITY
-- =====================================================

CREATE FUNCTION private.enforce_academy_enrollment_integrity()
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

            PERFORM private.require_academy_permission(
                'academy.enrollments.manage'
            );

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


-- The trigger name ensures that the integrity lock
-- is acquired before the existing capacity guard.

CREATE TRIGGER course_enrollments_00_integrity_guard
    BEFORE INSERT OR UPDATE
    ON public.course_enrollments
    FOR EACH ROW
    EXECUTE FUNCTION
        private.enforce_academy_enrollment_integrity();


-- =====================================================
-- SECTION 9: PAYMENT INTEGRITY
-- =====================================================

CREATE FUNCTION private.enforce_academy_payment_integrity()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$

DECLARE
    v_original public.academy_payments%ROWTYPE;

BEGIN

    PERFORM private.lock_academy_integrity();

    IF TG_OP = 'UPDATE' THEN

        IF OLD.verification_status IN (
            'verified',
            'rejected'
        ) THEN
            RAISE EXCEPTION
                'Finalised payment records cannot be modified.'
                USING ERRCODE = '23514';
        END IF;

        IF (
            to_jsonb(NEW) - ARRAY[
                'verification_status',
                'verified_by',
                'verified_at',
                'verification_notes',
                'updated_at'
            ]
        ) IS DISTINCT FROM (
            to_jsonb(OLD) - ARRAY[
                'verification_status',
                'verified_by',
                'verified_at',
                'verification_notes',
                'updated_at'
            ]
        ) THEN
            RAISE EXCEPTION
                'Original payment claim details cannot be modified.'
                USING ERRCODE = '23514';
        END IF;

        IF NEW.verification_status NOT IN (
            'verified',
            'rejected'
        ) THEN
            RAISE EXCEPTION
                'A payment claim can only be verified or rejected.'
                USING ERRCODE = '23514';
        END IF;

        PERFORM private.require_academy_permission(
            'academy.payments.verify'
        );

        IF NEW.verified_by IS DISTINCT FROM auth.uid() THEN
            RAISE EXCEPTION
                'Invalid payment verification actor.'
                USING ERRCODE = '42501';
        END IF;

    ELSE

        IF NEW.transaction_type = 'payment' THEN

            PERFORM private.require_academy_permission(
                'academy.payments.record'
            );

            IF NEW.verification_status <> 'pending_verification'
            THEN
                RAISE EXCEPTION
                    'New payment claims require manual verification.'
                    USING ERRCODE = '23514';
            END IF;

            PERFORM private.require_academy_customer(
                NEW.customer_id
            );

        ELSE

            PERFORM private.require_academy_super_admin();

            SELECT *
            INTO v_original
            FROM public.academy_payments
            WHERE id = NEW.original_payment_id;

            IF NOT FOUND
                OR v_original.transaction_type <> 'payment'
                OR v_original.verification_status <> 'verified'
                OR v_original.customer_id IS DISTINCT FROM
                    NEW.customer_id
            THEN
                RAISE EXCEPTION
                    'Invalid original payment for reversal.'
                    USING ERRCODE = '23514';
            END IF;

            IF NEW.amount >
                private.academy_net_payment(v_original.id)
            THEN
                RAISE EXCEPTION
                    'Reversal exceeds the remaining verified payment.'
                    USING ERRCODE = '23514';
            END IF;

            IF NEW.verified_by IS DISTINCT FROM auth.uid() THEN
                RAISE EXCEPTION
                    'Invalid reversal verification actor.'
                    USING ERRCODE = '42501';
            END IF;

        END IF;

        IF NEW.recorded_by IS DISTINCT FROM auth.uid() THEN
            RAISE EXCEPTION
                'Invalid payment recording actor.'
                USING ERRCODE = '42501';
        END IF;

    END IF;

    RETURN NEW;

END;
$function$;


CREATE TRIGGER academy_payments_integrity_guard
    BEFORE INSERT OR UPDATE
    ON public.academy_payments
    FOR EACH ROW
    EXECUTE FUNCTION
        private.enforce_academy_payment_integrity();


-- =====================================================
-- SECTION 10: ALLOCATION INTEGRITY
-- =====================================================

CREATE FUNCTION private.enforce_academy_allocation_integrity()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$

DECLARE
    v_payment public.academy_payments%ROWTYPE;
    v_enrollment public.course_enrollments%ROWTYPE;
    v_original public.academy_payment_allocations%ROWTYPE;
    v_reversed NUMERIC;
    v_available NUMERIC;
    v_outstanding NUMERIC;

BEGIN

    IF TG_OP = 'UPDATE' THEN
        RAISE EXCEPTION
            'Payment allocations are immutable.'
            USING ERRCODE = '23514';
    END IF;

    PERFORM private.lock_academy_integrity();

    SELECT *
    INTO v_payment
    FROM public.academy_payments
    WHERE id = NEW.payment_id;

    IF NOT FOUND
        OR v_payment.verification_status <> 'verified'
    THEN
        RAISE EXCEPTION
            'Allocations require a verified transaction.'
            USING ERRCODE = '23514';
    END IF;

    SELECT *
    INTO v_enrollment
    FROM public.course_enrollments
    WHERE id = NEW.enrollment_id;

    IF NOT FOUND
        OR v_enrollment.customer_id IS DISTINCT FROM
            v_payment.customer_id
    THEN
        RAISE EXCEPTION
            'Payments and enrolments must belong to the same customer.'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.allocated_by IS DISTINCT FROM auth.uid() THEN
        RAISE EXCEPTION
            'Invalid payment allocation actor.'
            USING ERRCODE = '42501';
    END IF;

    IF NEW.allocation_type = 'allocation' THEN

        PERFORM private.require_academy_permission(
            'academy.payments.verify'
        );

        IF v_payment.transaction_type <> 'payment' THEN
            RAISE EXCEPTION
                'Ordinary allocations require an original payment.'
                USING ERRCODE = '23514';
        END IF;

        IF v_enrollment.status IN ('withdrawn', 'cancelled') THEN
            RAISE EXCEPTION
                'New allocations are unavailable for cancelled or withdrawn enrolments.'
                USING ERRCODE = '23514';
        END IF;

        v_available :=
            private.academy_net_payment(v_payment.id)
            - private.academy_net_allocated(v_payment.id);

        v_outstanding :=
            v_enrollment.agreed_fee
            - private.academy_enrollment_net_paid(
                v_enrollment.id
            );

        IF NEW.allocated_amount > v_available THEN
            RAISE EXCEPTION
                'Allocation exceeds the available payment balance.'
                USING ERRCODE = '23514';
        END IF;

        IF NEW.allocated_amount > v_outstanding THEN
            RAISE EXCEPTION
                'Allocation exceeds the outstanding enrolment fee.'
                USING ERRCODE = '23514';
        END IF;

    ELSE

        PERFORM private.require_academy_super_admin();

        IF v_payment.transaction_type <> 'reversal' THEN
            RAISE EXCEPTION
                'Allocation reversals require a payment reversal.'
                USING ERRCODE = '23514';
        END IF;

        SELECT *
        INTO v_original
        FROM public.academy_payment_allocations
        WHERE id = NEW.original_allocation_id;

        IF NOT FOUND
            OR v_original.allocation_type <> 'allocation'
            OR v_original.payment_id IS DISTINCT FROM
                v_payment.original_payment_id
            OR v_original.enrollment_id IS DISTINCT FROM
                NEW.enrollment_id
        THEN
            RAISE EXCEPTION
                'Invalid original allocation for reversal.'
                USING ERRCODE = '23514';
        END IF;

        SELECT COALESCE(sum(a.allocated_amount), 0)
        INTO v_reversed
        FROM public.academy_payment_allocations a
        WHERE a.original_allocation_id = v_original.id
            AND a.allocation_type = 'reversal';

        IF NEW.allocated_amount >
            v_original.allocated_amount - v_reversed
        THEN
            RAISE EXCEPTION
                'Allocation reversal exceeds the original remaining allocation.'
                USING ERRCODE = '23514';
        END IF;

        SELECT COALESCE(sum(a.allocated_amount), 0)
        INTO v_reversed
        FROM public.academy_payment_allocations a
        WHERE a.payment_id = v_payment.id
            AND a.allocation_type = 'reversal';

        IF v_reversed + NEW.allocated_amount >
            v_payment.amount
        THEN
            RAISE EXCEPTION
                'Allocation reversals exceed the payment reversal amount.'
                USING ERRCODE = '23514';
        END IF;

    END IF;

    RETURN NEW;

END;
$function$;


CREATE TRIGGER academy_allocations_integrity_guard
    BEFORE INSERT OR UPDATE
    ON public.academy_payment_allocations
    FOR EACH ROW
    EXECUTE FUNCTION
        private.enforce_academy_allocation_integrity();


-- =====================================================
-- SECTION 11: DEFERRED FINANCIAL BALANCE VALIDATION
-- =====================================================

CREATE FUNCTION private.validate_academy_payment_balance()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$

DECLARE
    v_payment_id UUID;
    v_original_id UUID;
    v_net NUMERIC;
    v_allocated NUMERIC;

BEGIN

    IF TG_TABLE_NAME = 'academy_payments' THEN
        v_payment_id := NEW.id;
    ELSE
        v_payment_id := NEW.payment_id;
    END IF;

    SELECT COALESCE(
        p.original_payment_id,
        p.id
    )
    INTO v_original_id
    FROM public.academy_payments p
    WHERE p.id = v_payment_id;

    v_net :=
        private.academy_net_payment(v_original_id);

    v_allocated :=
        private.academy_net_allocated(v_original_id);

    IF v_net < 0
        OR v_allocated < 0
        OR v_allocated > v_net
    THEN
        RAISE EXCEPTION
            'The transaction would leave an invalid payment balance.'
            USING ERRCODE = '23514';
    END IF;

    RETURN NULL;

END;
$function$;


CREATE CONSTRAINT TRIGGER academy_payments_balance_guard
    AFTER INSERT OR UPDATE
    ON public.academy_payments
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW
    EXECUTE FUNCTION
        private.validate_academy_payment_balance();


CREATE CONSTRAINT TRIGGER academy_allocations_balance_guard
    AFTER INSERT
    ON public.academy_payment_allocations
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW
    EXECUTE FUNCTION
        private.validate_academy_payment_balance();


-- =====================================================
-- SECTION 12: TEMPORARY CUSTOMER MERGE PROTECTION
-- =====================================================

CREATE FUNCTION private.prevent_unsafe_academy_customer_merge()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$

BEGIN

    IF NEW.merged_into_customer_id IS NOT NULL
        AND NEW.merged_into_customer_id IS DISTINCT FROM
            OLD.merged_into_customer_id
    THEN

        PERFORM private.lock_academy_integrity();

        IF EXISTS (
            SELECT 1
            FROM public.academy_participants p
            WHERE p.customer_id IN (
                OLD.id,
                NEW.merged_into_customer_id
            )
            OR p.individual_customer_id IN (
                OLD.id,
                NEW.merged_into_customer_id
            )
        )
        OR EXISTS (
            SELECT 1
            FROM public.course_registrations r
            WHERE r.customer_id IN (
                OLD.id,
                NEW.merged_into_customer_id
            )
        )
        OR EXISTS (
            SELECT 1
            FROM public.course_enrollments e
            WHERE e.customer_id IN (
                OLD.id,
                NEW.merged_into_customer_id
            )
        )
        OR EXISTS (
            SELECT 1
            FROM public.academy_payments p
            WHERE p.customer_id IN (
                OLD.id,
                NEW.merged_into_customer_id
            )
        )
        THEN

            RAISE EXCEPTION
                'Customer merge requires Academy identity reconciliation.'
                USING ERRCODE = '23514';

        END IF;

    END IF;

    -- Prevent a customer type change from invalidating
    -- an existing participant relationship.

    IF NEW.customer_type IS DISTINCT FROM OLD.customer_type
        AND EXISTS (
            SELECT 1
            FROM public.academy_participants p
            WHERE p.customer_id = OLD.id
                OR p.individual_customer_id = OLD.id
        )
    THEN
        RAISE EXCEPTION
            'Customer type cannot change while Academy participant relationships exist.'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;

END;
$function$;


CREATE TRIGGER customers_academy_integrity_guard
    BEFORE UPDATE OF
        merged_into_customer_id,
        customer_type
    ON public.customers
    FOR EACH ROW
    EXECUTE FUNCTION
        private.prevent_unsafe_academy_customer_merge();


-- =====================================================
-- SECTION 13: RESTRICT FUNCTION EXECUTION
-- =====================================================

REVOKE ALL ON FUNCTION

    private.lock_academy_integrity(),

    private.academy_net_payment(UUID),

    private.academy_net_allocated(UUID),

    private.academy_enrollment_net_paid(UUID),

    private.academy_payment_shortfall(UUID),

    private.prevent_academy_delete(),

    private.enforce_academy_course_integrity(),

    private.enforce_academy_cohort_integrity(),

    private.enforce_academy_participant_integrity(),

    private.enforce_academy_registration_integrity(),

    private.enforce_academy_enrollment_integrity(),

    private.enforce_academy_payment_integrity(),

    private.enforce_academy_allocation_integrity(),

    private.validate_academy_payment_balance(),

    private.prevent_unsafe_academy_customer_merge()

FROM PUBLIC,
     anon,
     authenticated,
     service_role,
     bynatek_enquiry_gateway;


-- =====================================================
-- SECTION 14: DOCUMENTATION
-- =====================================================

COMMENT ON FUNCTION
    private.lock_academy_integrity()
IS
    'Coordinates Academy integrity operations with existing customer identity operations. Controlled RPCs must acquire locks before row mutations.';

COMMENT ON FUNCTION
    private.academy_payment_shortfall(UUID)
IS
    'Returns the shortfall against the required initial payment without changing enrolment status.';

COMMENT ON FUNCTION
    private.validate_academy_payment_balance()
IS
    'Validates final payment and allocation balances, permitting atomic payment and allocation reversals.';

COMMENT ON FUNCTION
    private.prevent_unsafe_academy_customer_merge()
IS
    'Temporary safeguard pending full Academy customer merge reconciliation in Step 21.4.5.';

COMMIT;
