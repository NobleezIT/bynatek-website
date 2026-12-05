BEGIN;
CREATE FUNCTION private.academy_customer_has_obligations(p_customer_id uuid) RETURNS boolean
LANGUAGE sql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
 SELECT EXISTS(SELECT 1 FROM public.course_registrations r LEFT JOIN public.academy_participants ap ON ap.id=r.participant_id LEFT JOIN public.customer_registration_requests cr ON cr.id=r.customer_registration_request_id
 WHERE (r.customer_id=p_customer_id OR ap.individual_customer_id=p_customer_id OR cr.customer_id=p_customer_id)
 AND (r.status IN ('pending','under_review') OR (r.status='approved' AND NOT EXISTS(SELECT 1 FROM public.course_enrollments e WHERE e.registration_id=r.id))))
 OR EXISTS(SELECT 1 FROM public.course_enrollments e JOIN public.academy_participants ap ON ap.id=e.participant_id WHERE (e.customer_id=p_customer_id OR ap.individual_customer_id=p_customer_id) AND (e.status IN ('pending_confirmation','confirmed','in_progress') OR e.agreed_fee>private.academy_enrollment_net_paid(e.id)))
 OR EXISTS(SELECT 1 FROM public.academy_payments p WHERE p.customer_id=p_customer_id AND p.verification_status='pending_verification');
$$;
REVOKE ALL ON FUNCTION private.academy_customer_has_obligations(uuid) FROM PUBLIC,anon,authenticated,service_role,bynatek_enquiry_gateway;
CREATE FUNCTION private.guard_academy_customer_lifecycle() RETURNS trigger
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_customer uuid;
BEGIN
 IF TG_TABLE_NAME='customers' THEN
  IF NEW.status='archived' AND OLD.status IS DISTINCT FROM NEW.status THEN v_customer:=OLD.id; END IF;
 ELSE
  IF OLD.department='academy' AND OLD.is_active AND NOT NEW.is_active THEN v_customer:=OLD.customer_id; END IF;
 END IF;
 IF v_customer IS NOT NULL THEN
  PERFORM private.lock_academy_integrity();
  IF private.academy_customer_has_obligations(v_customer) THEN RAISE EXCEPTION 'Resolve Academy registrations, enrolments and financial obligations first.' USING ERRCODE='23514'; END IF;
 END IF;
 RETURN NEW;
END; $$;
REVOKE ALL ON FUNCTION private.guard_academy_customer_lifecycle() FROM PUBLIC,anon,authenticated,service_role,bynatek_enquiry_gateway;
CREATE TRIGGER customers_academy_lifecycle_guard BEFORE UPDATE OF status ON public.customers FOR EACH ROW EXECUTE FUNCTION private.guard_academy_customer_lifecycle();
CREATE TRIGGER customer_departments_academy_lifecycle_guard BEFORE UPDATE OF is_active ON public.customer_departments FOR EACH ROW EXECUTE FUNCTION private.guard_academy_customer_lifecycle();
CREATE OR REPLACE FUNCTION public.archive_customer(
    p_customer_id UUID,
    p_expected_updated_at TIMESTAMPTZ,
    p_reason TEXT
)
RETURNS UUID
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_customer public.customers%ROWTYPE;
    v_reason TEXT;
BEGIN

    IF NOT private.is_super_admin() THEN
        RAISE EXCEPTION
            'Customer archival is not authorised.'
            USING ERRCODE = '42501';
    END IF;


    v_reason := lower(btrim(p_reason));


    IF v_reason IS NULL
        OR v_reason NOT IN (
            'no_longer_required',
            'customer_requested',
            'administrative_correction',
            'retention_review',
            'other'
        )
    THEN
        RAISE EXCEPTION
            'Invalid archival reason.'
            USING ERRCODE = '22023';
    END IF;


    PERFORM private.lock_academy_integrity();

    SELECT *
    INTO v_customer
    FROM public.customers
    WHERE id = p_customer_id
    FOR UPDATE;


    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Customer record not found.'
            USING ERRCODE = 'P0002';
    END IF;


    IF p_expected_updated_at IS NULL
        OR v_customer.updated_at
            IS DISTINCT FROM p_expected_updated_at
    THEN
        RAISE EXCEPTION
            'Customer record has changed. Reload before continuing.'
            USING ERRCODE = '40001';
    END IF;


    IF v_customer.status = 'archived' THEN
        RETURN p_customer_id;
    END IF;


    UPDATE public.customers
    SET
        status = 'archived',
        archived_at = now(),
        archived_by = auth.uid(),
        updated_by = auth.uid()
    WHERE id = p_customer_id;


    PERFORM private.write_audit_log(
        'CUSTOMER_ARCHIVED',
        'customer',
        p_customer_id,
        jsonb_build_object(
            'customer_reference',
                v_customer.customer_reference,
            'previous_status',
                v_customer.status,
            'new_status',
                'archived',
            'reason',
                v_reason
        )
    );


    RETURN p_customer_id;

END;
$$;
CREATE OR REPLACE FUNCTION public.deactivate_customer_department(
    p_customer_id UUID,
    p_department TEXT
)
RETURNS UUID
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_actor_id UUID;
    v_department TEXT;
    v_customer public.customers%ROWTYPE;
    v_relationship public.customer_departments%ROWTYPE;
BEGIN

    -- Verify administrative authority.

    IF NOT private.is_super_admin() THEN
        RAISE EXCEPTION
            'Department deactivation is not authorised.'
            USING ERRCODE = '42501';
    END IF;

    v_actor_id := auth.uid();

    v_department := lower(btrim(p_department));


    -- Validate the department.

    IF v_department IS NULL
        OR v_department NOT IN (
            'academy',
            'professional_services',
            'it_solutions',
            'find_an_expert',
            'finance'
        )
    THEN
        RAISE EXCEPTION
            'Invalid customer department.'
            USING ERRCODE = '22023';
    END IF;


    PERFORM private.lock_academy_integrity();

    -- Lock the customer record.

    SELECT *
    INTO v_customer
    FROM public.customers
    WHERE id = p_customer_id
    FOR UPDATE;


    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Customer record not found.'
            USING ERRCODE = 'P0002';
    END IF;


    -- Lock the departmental relationship.

    SELECT *
    INTO v_relationship
    FROM public.customer_departments
    WHERE customer_id = p_customer_id
    AND department = v_department
    FOR UPDATE;


    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Customer department relationship not found.'
            USING ERRCODE = 'P0002';
    END IF;


    -- Avoid unnecessary repeated deactivation.

    IF NOT v_relationship.is_active THEN
        RETURN p_customer_id;
    END IF;


    -- Revoke departmental access without deleting
    -- the relationship record.

    UPDATE public.customer_departments
    SET
        is_active = false,
        deactivated_by = v_actor_id,
        deactivated_at = now()
    WHERE customer_id = p_customer_id
    AND department = v_department;


    -- Record the deactivation.

    PERFORM private.write_audit_log(
        'CUSTOMER_DEPARTMENT_DEACTIVATED',
        'customer_department',
        p_customer_id,
        jsonb_build_object(
            'customer_reference',
                v_customer.customer_reference,
            'department',
                v_department,
            'is_active',
                false
        )
    );


    RETURN p_customer_id;

END;
$$;
COMMIT;
