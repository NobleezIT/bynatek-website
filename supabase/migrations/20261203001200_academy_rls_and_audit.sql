
BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- STEP 21.4.4J - ACADEMY RLS, PRIVILEGES AND AUDIT
-- =====================================================


-- =====================================================
-- SECTION 1: ROW LEVEL SECURITY
-- =====================================================

ALTER TABLE public.course_categories
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.courses
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.course_cohorts
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.academy_participants
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.course_registrations
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.course_enrollments
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.academy_payments
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.academy_payment_allocations
    ENABLE ROW LEVEL SECURITY;


-- =====================================================
-- SECTION 2: DIRECT TABLE PRIVILEGES
-- =====================================================

REVOKE ALL PRIVILEGES ON TABLE

    public.course_categories,
    public.courses,
    public.course_cohorts,
    public.academy_participants,
    public.course_registrations,
    public.course_enrollments,
    public.academy_payments,
    public.academy_payment_allocations

FROM PUBLIC,
     anon,
     authenticated,
     service_role,
     bynatek_enquiry_gateway;


-- =====================================================
-- SECTION 3: RESTRICTIVE RLS POLICIES
-- =====================================================

-- Academy tables are accessible through controlled
-- database operations rather than direct client queries.
--
-- Restrictive policies provide an additional safeguard
-- against accidental future permissive policies.
--
-- These policies do not constrain table owners or
-- database roles possessing BYPASSRLS.

CREATE POLICY academy_deny_direct_access
    ON public.course_categories
    AS RESTRICTIVE
    FOR ALL
    TO PUBLIC
    USING (false)
    WITH CHECK (false);


CREATE POLICY academy_deny_direct_access
    ON public.courses
    AS RESTRICTIVE
    FOR ALL
    TO PUBLIC
    USING (false)
    WITH CHECK (false);


CREATE POLICY academy_deny_direct_access
    ON public.course_cohorts
    AS RESTRICTIVE
    FOR ALL
    TO PUBLIC
    USING (false)
    WITH CHECK (false);


CREATE POLICY academy_deny_direct_access
    ON public.academy_participants
    AS RESTRICTIVE
    FOR ALL
    TO PUBLIC
    USING (false)
    WITH CHECK (false);


CREATE POLICY academy_deny_direct_access
    ON public.course_registrations
    AS RESTRICTIVE
    FOR ALL
    TO PUBLIC
    USING (false)
    WITH CHECK (false);


CREATE POLICY academy_deny_direct_access
    ON public.course_enrollments
    AS RESTRICTIVE
    FOR ALL
    TO PUBLIC
    USING (false)
    WITH CHECK (false);


CREATE POLICY academy_deny_direct_access
    ON public.academy_payments
    AS RESTRICTIVE
    FOR ALL
    TO PUBLIC
    USING (false)
    WITH CHECK (false);


CREATE POLICY academy_deny_direct_access
    ON public.academy_payment_allocations
    AS RESTRICTIVE
    FOR ALL
    TO PUBLIC
    USING (false)
    WITH CHECK (false);


-- =====================================================
-- SECTION 4: ACADEMY AUDIT HELPER
-- =====================================================

CREATE FUNCTION private.write_academy_audit_log(
    p_action TEXT,
    p_entity_type TEXT,
    p_entity_id UUID
)
RETURNS UUID
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$

DECLARE

    v_actor_id UUID;
    v_audit_id UUID;
    v_required_permission TEXT;

BEGIN

    -- Derive the actor from the authenticated session.
    -- Never accept an externally supplied actor ID.

    v_actor_id := auth.uid();

    IF v_actor_id IS NULL
        OR NOT private.is_active_staff()
    THEN

        RAISE EXCEPTION
            'Unauthorised Academy audit operation.'
            USING ERRCODE = '42501';

    END IF;


    -- Every audit event must identify its entity.

    IF p_entity_id IS NULL THEN

        RAISE EXCEPTION
            'An Academy audit entity ID is required.'
            USING ERRCODE = '22023';

    END IF;


    -- Validate the action/entity combination and
    -- determine the corresponding permission.

    v_required_permission :=

        CASE

            -- Course categories

            WHEN p_entity_type = 'course_category'
                AND p_action IN (
                    'ACADEMY_CATEGORY_CREATED',
                    'ACADEMY_CATEGORY_UPDATED',
                    'ACADEMY_CATEGORY_ACTIVATED',
                    'ACADEMY_CATEGORY_DEACTIVATED'
                )
            THEN 'academy.courses.manage'


            -- Courses

            WHEN p_entity_type = 'course'
                AND p_action IN (
                    'ACADEMY_COURSE_CREATED',
                    'ACADEMY_COURSE_UPDATED'
                )
            THEN 'academy.courses.manage'

            WHEN p_entity_type = 'course'
                AND p_action IN (
                    'ACADEMY_COURSE_PUBLISHED',
                    'ACADEMY_COURSE_UNPUBLISHED'
                )
            THEN 'academy.courses.publish'

            WHEN p_entity_type = 'course'
                AND p_action =
                    'ACADEMY_COURSE_ARCHIVED'
            THEN 'academy.courses.archive'


            -- Cohorts

            WHEN p_entity_type = 'course_cohort'
                AND p_action IN (
                    'ACADEMY_COHORT_CREATED',
                    'ACADEMY_COHORT_UPDATED',
                    'ACADEMY_COHORT_SCHEDULED',
                    'ACADEMY_COHORT_REGISTRATION_OPENED',
                    'ACADEMY_COHORT_REGISTRATION_CLOSED',
                    'ACADEMY_COHORT_CAPACITY_CHANGED',
                    'ACADEMY_COHORT_STARTED',
                    'ACADEMY_COHORT_COMPLETED',
                    'ACADEMY_COHORT_CANCELLED'
                )
            THEN 'academy.cohorts.manage'


            -- Participants

            WHEN p_entity_type = 'academy_participant'
                AND p_action IN (
                    'ACADEMY_PARTICIPANT_CREATED',
                    'ACADEMY_PARTICIPANT_UPDATED',
                    'ACADEMY_PARTICIPANT_DEACTIVATED',
                    'ACADEMY_PARTICIPANT_REACTIVATED'
                )
            THEN 'academy.enrollments.manage'


            -- Registrations

            WHEN p_entity_type = 'course_registration'
                AND p_action =
                    'ACADEMY_REGISTRATION_CREATED'
            THEN 'academy.registrations.create'

            WHEN p_entity_type = 'course_registration'
                AND p_action IN (
                    'ACADEMY_REGISTRATION_REVIEW_STARTED',
                    'ACADEMY_REGISTRATION_CUSTOMER_LINKED',
                    'ACADEMY_REGISTRATION_PARTICIPANT_LINKED',
                    'ACADEMY_REGISTRATION_APPROVED',
                    'ACADEMY_REGISTRATION_REJECTED',
                    'ACADEMY_REGISTRATION_CANCELLED'
                )
            THEN 'academy.registrations.review'


            -- Enrolments and reservations

            WHEN p_entity_type = 'course_enrollment'
                AND p_action IN (
                    'ACADEMY_ENROLLMENT_CREATED',
                    'ACADEMY_ENROLLMENT_RESERVED',
                    'ACADEMY_RESERVATION_EXTENDED',
                    'ACADEMY_RESERVATION_RELEASED',
                    'ACADEMY_ENROLLMENT_CONFIRMED',
                    'ACADEMY_ENROLLMENT_STARTED',
                    'ACADEMY_ENROLLMENT_COMPLETED',
                    'ACADEMY_ENROLLMENT_WITHDRAWN',
                    'ACADEMY_ENROLLMENT_CANCELLED'
                )
            THEN 'academy.enrollments.manage'

            WHEN p_entity_type = 'course_enrollment'
                AND p_action =
                    'ACADEMY_DISCOUNT_APPROVED'
            THEN 'academy.fees.manage'


            -- Payments

            WHEN p_entity_type = 'academy_payment'
                AND p_action =
                    'ACADEMY_PAYMENT_RECORDED'
            THEN 'academy.payments.record'

            WHEN p_entity_type = 'academy_payment'
                AND p_action IN (
                    'ACADEMY_PAYMENT_VERIFIED',
                    'ACADEMY_PAYMENT_REJECTED'
                )
            THEN 'academy.payments.verify'

            WHEN p_entity_type = 'academy_payment'
                AND p_action =
                    'ACADEMY_PAYMENT_REVERSED'
            THEN 'super_admin_only'


            -- Payment allocations

            WHEN p_entity_type =
                'academy_payment_allocation'
                AND p_action =
                    'ACADEMY_PAYMENT_ALLOCATED'
            THEN 'academy.payments.verify'

            WHEN p_entity_type =
                'academy_payment_allocation'
                AND p_action =
                    'ACADEMY_ALLOCATION_REVERSED'
            THEN 'super_admin_only'

            ELSE NULL

        END;


    IF v_required_permission IS NULL THEN

        RAISE EXCEPTION
            'Invalid Academy audit action or entity type.'
            USING ERRCODE = '22023';

    END IF;


    -- Enforce operation-specific authority.

    IF v_required_permission = 'super_admin_only'
    THEN

        PERFORM private.require_academy_super_admin();

    ELSE

        PERFORM private.require_academy_permission(
            v_required_permission
        );

    END IF;


    -- Write a minimal audit record.
    --
    -- Do not accept arbitrary JSON details.
    -- Do not duplicate participant names, contact
    -- details, guardian consent, payment references
    -- or financial evidence in the audit table.

    INSERT INTO public.audit_logs (
        actor_id,
        action,
        entity_type,
        entity_id,
        details
    )
    VALUES (
        v_actor_id,
        p_action,
        p_entity_type,
        p_entity_id,
        jsonb_build_object(
            'module', 'academy',
            'source', 'staff_operation'
        )
    )
    RETURNING id INTO v_audit_id;


    RETURN v_audit_id;

END;

$function$;


-- =====================================================
-- SECTION 5: RESTRICT AUDIT HELPER EXECUTION
-- =====================================================

REVOKE ALL ON FUNCTION
    private.write_academy_audit_log(
        TEXT,
        TEXT,
        UUID
    )

FROM PUBLIC,
     anon,
     authenticated,
     service_role,
     bynatek_enquiry_gateway;


-- =====================================================
-- SECTION 6: DOCUMENTATION
-- =====================================================

COMMENT ON FUNCTION
    private.write_academy_audit_log(
        TEXT,
        TEXT,
        UUID
    )
IS
    'Internal Academy audit helper. Validates action/entity combinations, enforces operation-specific staff permissions, derives the actor from auth.uid(), and records minimal metadata in the existing audit_logs table.';


COMMIT;
