
BEGIN;

-- ==========================================
-- BYNATEK DIGITAL LIMITED
-- Migration 001: Administration Foundation
-- ==========================================


-- 1. STAFF PROFILES

CREATE TABLE public.staff_profiles (
    id UUID PRIMARY KEY
        REFERENCES auth.users(id) ON DELETE CASCADE,

    full_name TEXT NOT NULL
        CHECK (char_length(trim(full_name)) > 0),

    is_active BOOLEAN NOT NULL DEFAULT true,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);


-- 2. ADMINISTRATIVE ROLES

CREATE TABLE public.roles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    name TEXT NOT NULL,

    slug TEXT NOT NULL UNIQUE,

    description TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);


-- 3. STAFF ROLE ASSIGNMENTS

CREATE TABLE public.staff_roles (
    staff_id UUID NOT NULL
        REFERENCES public.staff_profiles(id)
        ON DELETE CASCADE,

    role_id UUID NOT NULL
        REFERENCES public.roles(id)
        ON DELETE RESTRICT,

    assigned_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    PRIMARY KEY (staff_id, role_id)
);

CREATE INDEX staff_roles_role_id_idx
ON public.staff_roles(role_id);


-- 4. AUDIT LOGS

CREATE TABLE public.audit_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    actor_id UUID
        REFERENCES auth.users(id)
        ON DELETE SET NULL,

    action TEXT NOT NULL,

    entity_type TEXT NOT NULL,

    entity_id UUID,

    details JSONB NOT NULL DEFAULT '{}'::JSONB,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX audit_logs_actor_id_idx
ON public.audit_logs(actor_id);

CREATE INDEX audit_logs_created_at_idx
ON public.audit_logs(created_at DESC);

CREATE INDEX audit_logs_entity_idx
ON public.audit_logs(entity_type, entity_id);


-- 5. INSERT DEFAULT ROLES

INSERT INTO public.roles
    (name, slug, description)
VALUES
(
    'Super Admin',
    'super_admin',
    'Overall system administration'
),
(
    'Academy Manager',
    'academy_manager',
    'Manages courses and enrolments'
),
(
    'Services Manager',
    'services_manager',
    'Manages professional services and IT solutions'
),
(
    'Expert Coordinator',
    'expert_coordinator',
    'Manages instructors, tutors and expert matching'
),
(
    'Content Manager',
    'content_manager',
    'Manages articles and website content'
),
(
    'Finance Officer',
    'finance_officer',
    'Manages payments, refunds and payouts'
);


-- 6. AUTOMATIC UPDATED_AT FUNCTION

CREATE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$;

CREATE TRIGGER staff_profiles_updated_at
BEFORE UPDATE ON public.staff_profiles
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();


-- 7. PRIVATE SECURITY SCHEMA

CREATE SCHEMA IF NOT EXISTS private;

REVOKE ALL ON SCHEMA private FROM PUBLIC;
REVOKE ALL ON SCHEMA private FROM anon;

GRANT USAGE ON SCHEMA private TO authenticated;


-- 8. CHECK WHETHER CURRENT USER IS ACTIVE STAFF

CREATE FUNCTION private.is_active_staff()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.staff_profiles
        WHERE id = (SELECT auth.uid())
        AND is_active = true
    );
$$;


-- 9. CHECK WHETHER CURRENT USER HAS A ROLE

CREATE FUNCTION private.has_role(required_role TEXT)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.staff_profiles AS sp
        JOIN public.staff_roles AS sr
            ON sp.id = sr.staff_id
        JOIN public.roles AS r
            ON sr.role_id = r.id
        WHERE sp.id = (SELECT auth.uid())
        AND sp.is_active = true
        AND r.slug = required_role
    );
$$;


-- 10. SUPER ADMIN CHECK

CREATE FUNCTION private.is_super_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT private.has_role('super_admin');
$$;


-- 11. RESTRICT SECURITY FUNCTIONS

REVOKE ALL ON FUNCTION private.is_active_staff()
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION private.has_role(TEXT)
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION private.is_super_admin()
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION private.is_active_staff()
TO authenticated;

GRANT EXECUTE ON FUNCTION private.has_role(TEXT)
TO authenticated;

GRANT EXECUTE ON FUNCTION private.is_super_admin()
TO authenticated;


-- 12. ENABLE ROW-LEVEL SECURITY

ALTER TABLE public.staff_profiles
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.roles
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.staff_roles
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.audit_logs
ENABLE ROW LEVEL SECURITY;


-- 13. REMOVE DEFAULT CLIENT PERMISSIONS

REVOKE ALL ON TABLE
    public.staff_profiles,
    public.roles,
    public.staff_roles,
    public.audit_logs
FROM PUBLIC, anon, authenticated;


-- 14. GRANT NECESSARY TABLE PERMISSIONS

GRANT SELECT ON TABLE
    public.staff_profiles,
    public.roles,
    public.staff_roles,
    public.audit_logs
TO authenticated;

GRANT INSERT, UPDATE ON TABLE
    public.staff_profiles
TO authenticated;

GRANT INSERT, DELETE ON TABLE
    public.staff_roles
TO authenticated;


-- 15. STAFF PROFILE POLICIES

CREATE POLICY "Staff can view own active profile"
ON public.staff_profiles
FOR SELECT
TO authenticated
USING (
    id = (SELECT auth.uid())
    AND is_active = true
);

CREATE POLICY "Super admins can view staff profiles"
ON public.staff_profiles
FOR SELECT
TO authenticated
USING (
    (SELECT private.is_super_admin())
);

CREATE POLICY "Super admins can create staff profiles"
ON public.staff_profiles
FOR INSERT
TO authenticated
WITH CHECK (
    (SELECT private.is_super_admin())
);

CREATE POLICY "Super admins can update staff profiles"
ON public.staff_profiles
FOR UPDATE
TO authenticated
USING (
    (SELECT private.is_super_admin())
)
WITH CHECK (
    (SELECT private.is_super_admin())
);


-- 16. ROLE POLICIES

CREATE POLICY "Active staff can view roles"
ON public.roles
FOR SELECT
TO authenticated
USING (
    (SELECT private.is_active_staff())
);


-- 17. STAFF ROLE POLICIES

CREATE POLICY "Active staff can view own roles"
ON public.staff_roles
FOR SELECT
TO authenticated
USING (
    staff_id = (SELECT auth.uid())
    AND (SELECT private.is_active_staff())
);

CREATE POLICY "Super admins can view all assignments"
ON public.staff_roles
FOR SELECT
TO authenticated
USING (
    (SELECT private.is_super_admin())
);

CREATE POLICY "Super admins can assign roles"
ON public.staff_roles
FOR INSERT
TO authenticated
WITH CHECK (
    (SELECT private.is_super_admin())
);

CREATE POLICY "Super admins can remove roles"
ON public.staff_roles
FOR DELETE
TO authenticated
USING (
    (SELECT private.is_super_admin())
);


-- 18. AUDIT LOG POLICIES

CREATE POLICY "Super admins can view audit logs"
ON public.audit_logs
FOR SELECT
TO authenticated
USING (
    (SELECT private.is_super_admin())
);


COMMIT;
