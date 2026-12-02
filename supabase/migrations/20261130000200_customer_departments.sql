BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- Step 20.4.3: Customer Departmental Relationships
-- =====================================================

CREATE TABLE public.customer_departments (
    customer_id UUID NOT NULL
        REFERENCES public.customers(id)
        ON DELETE RESTRICT,

    department TEXT NOT NULL,

    is_active BOOLEAN NOT NULL DEFAULT true,

    assigned_by UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    assigned_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    deactivated_by UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    deactivated_at TIMESTAMPTZ,

    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT customer_departments_pkey
        PRIMARY KEY (customer_id, department),

    CONSTRAINT customer_departments_department_check
        CHECK (
            department IN (
                'academy',
                'professional_services',
                'it_solutions',
                'find_an_expert',
                'finance'
            )
        ),

    CONSTRAINT customer_departments_activation_check
        CHECK (
            (
                is_active = true
                AND deactivated_by IS NULL
                AND deactivated_at IS NULL
            )
            OR
            (
                is_active = false
                AND deactivated_by IS NOT NULL
                AND deactivated_at IS NOT NULL
            )
        ),

    CONSTRAINT customer_departments_date_check
        CHECK (
            deactivated_at IS NULL
            OR deactivated_at >= assigned_at
        )
);


-- Immediate security lockdown

ALTER TABLE public.customer_departments
    ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.customer_departments
FROM PUBLIC, anon, authenticated;


-- Documentation

COMMENT ON TABLE public.customer_departments IS
    'Authorised departmental relationships for Bynatek customers.';

COMMENT ON COLUMN public.customer_departments.department IS
    'Business department associated with the customer.';

COMMENT ON COLUMN public.customer_departments.is_active IS
    'Determines whether the departmental relationship is currently active.';

COMMENT ON COLUMN public.customer_departments.assigned_by IS
    'Staff member responsible for establishing the relationship.';

COMMIT;