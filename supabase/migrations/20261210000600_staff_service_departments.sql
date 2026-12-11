BEGIN;

CREATE TABLE private.staff_service_departments (
    staff_id uuid NOT NULL REFERENCES public.staff_profiles(id) ON DELETE CASCADE,
    department text NOT NULL CHECK (department IN ('professional_services', 'it_solutions')),
    PRIMARY KEY (staff_id, department)
);
ALTER TABLE private.staff_service_departments ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.staff_service_departments
FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;

CREATE OR REPLACE FUNCTION private.has_service_permission(
    p_permission text,
    p_department text
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$

    SELECT COALESCE(
        private.is_active_staff()
        AND p_department IN (
            'professional_services',
            'it_solutions'
        )
        AND (
            private.is_super_admin()
            OR EXISTS (
                SELECT 1 FROM private.staff_service_departments AS assignment
                WHERE assignment.staff_id = auth.uid()
                  AND assignment.department = p_department
            )
        )
        AND CASE

            WHEN p_permission IN (
                'services.catalog.manage',
                'services.requests.view',
                'services.requests.manage',
                'services.quotations.manage',
                'services.delivery.manage'
            )
            THEN (
                private.is_super_admin()
                OR private.has_role('services_manager')
            )

            WHEN p_permission IN (
                'services.finance.view',
                'services.payments.record'
            )
            THEN (
                private.is_super_admin()
                OR private.has_role('services_manager')
                OR private.has_role('finance_officer')
            )

            WHEN p_permission IN (
                'services.payments.verify',
                'services.payments.allocate'
            )
            THEN (
                private.is_super_admin()
                OR private.has_role('finance_officer')
            )

            WHEN p_permission IN (
                'services.payments.reverse',
                'services.requests.reopen'
            )
            THEN private.is_super_admin()

            ELSE false

        END,
        false
    );

$function$;


CREATE FUNCTION public.can_access_service_workspace(p_department text)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
    SELECT private.can_manage_services(p_department)
        OR private.can_access_service_finance(p_department);
$$;

CREATE FUNCTION public.set_staff_service_department(p_staff_id uuid, p_department text, p_assigned boolean)
RETURNS boolean
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
    changed boolean;
BEGIN
    IF NOT private.is_super_admin() THEN
        RAISE EXCEPTION 'Only a Super Administrator can change service department assignments.'
            USING ERRCODE = '42501';
    END IF;
    IF p_staff_id IS NULL OR p_department IS NULL
        OR p_department NOT IN ('professional_services', 'it_solutions')
        OR p_assigned IS NULL THEN
        RAISE EXCEPTION 'A staff member, service department and assignment decision are required.'
            USING ERRCODE = '22023';
    END IF;

    IF p_assigned THEN
        IF NOT EXISTS (
            SELECT 1 FROM public.staff_profiles AS staff
            JOIN public.staff_roles AS role_assignment ON role_assignment.staff_id = staff.id
            JOIN public.roles AS role ON role.id = role_assignment.role_id
            WHERE staff.id = p_staff_id AND staff.is_active
              AND role.slug IN ('services_manager', 'finance_officer')
        ) THEN
            RAISE EXCEPTION 'The staff member must have an active delegated service role.'
                USING ERRCODE = '22023';
        END IF;
        INSERT INTO private.staff_service_departments (staff_id, department)
        VALUES (p_staff_id, p_department) ON CONFLICT DO NOTHING;
        changed := FOUND;
    ELSE
        DELETE FROM private.staff_service_departments
        WHERE staff_id = p_staff_id AND department = p_department;
        changed := FOUND;
    END IF;

    IF changed THEN
        INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, details)
        VALUES (
            auth.uid(), 'STAFF_SERVICE_DEPARTMENT_CHANGED', 'staff_profile', p_staff_id,
            jsonb_build_object('department', p_department, 'assigned', p_assigned)
        );
    END IF;
    RETURN changed;
END;
$$;

REVOKE ALL ON FUNCTION public.can_access_service_workspace(text),
    public.set_staff_service_department(uuid, text, boolean)
FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.can_access_service_workspace(text),
    public.set_staff_service_department(uuid, text, boolean) TO authenticated;

COMMIT;
