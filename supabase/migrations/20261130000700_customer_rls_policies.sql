BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- Step 20.4.8: Customer Management RLS Policies
-- =====================================================


-- =====================================================
-- 1. ENSURE ROW LEVEL SECURITY REMAINS ENABLED
-- =====================================================

ALTER TABLE public.customers
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.customer_departments
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.contact_enquiries
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.customer_registration_requests
    ENABLE ROW LEVEL SECURITY;


-- =====================================================
-- 2. RESET APPLICATION TABLE PRIVILEGES
-- =====================================================

REVOKE ALL ON TABLE
    public.customers,
    public.customer_departments,
    public.contact_enquiries,
    public.customer_registration_requests
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON SEQUENCE
    public.customer_reference_seq,
    public.enquiry_reference_seq
FROM PUBLIC, anon, authenticated;


-- =====================================================
-- 3. GRANT LIMITED TABLE READ PRIVILEGES
-- =====================================================

GRANT SELECT ON TABLE
    public.customers,
    public.customer_departments
TO authenticated;


-- =====================================================
-- 4. CUSTOMER SELECT POLICY
-- =====================================================

CREATE POLICY "Authorised staff can view full customer records"
ON public.customers
FOR SELECT
TO authenticated
USING (
    private.can_view_customer_full(id)
);


-- =====================================================
-- 5. CUSTOMER DEPARTMENT SELECT POLICIES
-- =====================================================

CREATE POLICY "Super admins can view all customer departments"
ON public.customer_departments
FOR SELECT
TO authenticated
USING (
    (SELECT private.is_super_admin())
);


CREATE POLICY "Staff can view own active customer departments"
ON public.customer_departments
FOR SELECT
TO authenticated
USING (
    is_active = true

    AND private.can_access_department(department)

    AND private.can_view_customer(customer_id)
);


-- =====================================================
-- 6. CONTACT ENQUIRY SECURITY
-- =====================================================

-- No direct SELECT, INSERT, UPDATE or DELETE privileges.
--
-- Enquiry records will be accessed through controlled
-- database operations that enforce departmental scope
-- and protect restricted customer identifiers.
--
-- No application-facing RLS policies are introduced
-- for this table at this stage.


-- =====================================================
-- 7. CUSTOMER REGISTRATION REQUEST SECURITY
-- =====================================================

-- No direct SELECT, INSERT, UPDATE or DELETE privileges.
--
-- Controlled database operations will enforce request
-- visibility, review permissions and field restrictions.
--
-- Internal review notes and restricted customer IDs
-- must not be exposed to unauthorised requesters.


-- =====================================================
-- 8. DOCUMENTATION
-- =====================================================

COMMENT ON POLICY
    "Authorised staff can view full customer records"
ON public.customers
IS 'Allows super administrators and authorised non-finance departmental staff to read customer records.';

COMMENT ON POLICY
    "Super admins can view all customer departments"
ON public.customer_departments
IS 'Allows super administrators to inspect active and inactive departmental relationships.';

COMMENT ON POLICY
    "Staff can view own active customer departments"
ON public.customer_departments
IS 'Restricts departmental staff to active relationships within their authorised departments and visible customers.';

COMMIT;