BEGIN;
CREATE TABLE private.service_merge_context (
    transaction_id bigint PRIMARY KEY,
    source_customer uuid NOT NULL,
    target_customer uuid NOT NULL,
    CHECK (source_customer <> target_customer)
);
REVOKE ALL ON private.service_merge_context FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;

CREATE FUNCTION private.is_service_merge_transfer(p_old uuid, p_new uuid)
RETURNS boolean LANGUAGE sql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
 SELECT private.is_super_admin() AND EXISTS (
 SELECT 1 FROM private.service_merge_context c
 WHERE c.transaction_id = pg_catalog.txid_current()
 AND c.source_customer = p_old AND c.target_customer = p_new);
$$;
REVOKE ALL ON FUNCTION private.is_service_merge_transfer(uuid,uuid) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;

CREATE OR REPLACE FUNCTION private.guard_service_payment()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_original public.service_payments%ROWTYPE;
    v_reversed numeric;
BEGIN
    PERFORM private.lock_service_integrity();

    IF TG_OP = 'UPDATE' AND NEW.customer_id IS DISTINCT FROM OLD.customer_id
        AND private.is_service_merge_transfer(OLD.customer_id, NEW.customer_id) THEN
        IF (to_jsonb(NEW) - ARRAY['customer_id','updated_at']) IS DISTINCT FROM
           (to_jsonb(OLD) - ARRAY['customer_id','updated_at']) THEN
            RAISE EXCEPTION 'Merge may only transfer customer identity.' USING ERRCODE = '23514';
        END IF;
        RETURN NEW;
    END IF;


    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION
            'Service payment records cannot be deleted.'
            USING ERRCODE = '23514';
    END IF;

    IF TG_OP = 'INSERT' THEN

        IF NEW.transaction_type = 'payment' THEN

            IF NEW.verification_status <>
                'pending_verification'
            THEN
                RAISE EXCEPTION
                    'New payments must await verification.'
                    USING ERRCODE = '23514';
            END IF;

            IF NOT private.service_customer_is_eligible(
                NEW.customer_id,
                NEW.department
            ) THEN
                RAISE EXCEPTION
                    'An eligible canonical customer is required.'
                    USING ERRCODE = '23514';
            END IF;

        ELSIF NEW.transaction_type = 'reversal' THEN

            SELECT *
            INTO v_original
            FROM public.service_payments
            WHERE id = NEW.original_payment_id;

            IF NOT FOUND
                OR v_original.transaction_type <>
                    'payment'
                OR v_original.verification_status <>
                    'verified'
            THEN
                RAISE EXCEPTION
                    'Only verified original payments can be reversed.'
                    USING ERRCODE = '23514';
            END IF;

            IF NEW.customer_id <>
                v_original.customer_id
                OR NEW.department <>
                    v_original.department
                OR NEW.currency <>
                    v_original.currency
            THEN
                RAISE EXCEPTION
                    'Payment reversal identity mismatch.'
                    USING ERRCODE = '23514';
            END IF;

            v_reversed :=
                private.service_payment_reversed_amount(
                    v_original.id
                );

            IF NEW.amount >
                v_original.amount - v_reversed
            THEN
                RAISE EXCEPTION
                    'Reversal exceeds remaining payment amount.'
                    USING ERRCODE = '23514';
            END IF;

        END IF;

        IF NEW.payment_date >
            (clock_timestamp()
                AT TIME ZONE 'Africa/Lagos')::date
        THEN
            RAISE EXCEPTION
                'Payment date cannot be in the future.'
                USING ERRCODE = '23514';
        END IF;

        RETURN NEW;

    END IF;

    -- Protect original financial information.
    -- Customer merge integration will be implemented
    -- separately through a controlled operation.

    IF ROW(
        NEW.id,
        NEW.payment_reference,
        NEW.submission_id,
        NEW.customer_id,
        NEW.department,
        NEW.transaction_type,
        NEW.original_payment_id,
        NEW.amount,
        NEW.currency,
        NEW.payment_method,
        NEW.transaction_reference,
        NEW.payment_date,
        NEW.recording_notes,
        NEW.reversal_reason,
        NEW.recorded_by,
        NEW.created_at
    ) IS DISTINCT FROM ROW(
        OLD.id,
        OLD.payment_reference,
        OLD.submission_id,
        OLD.customer_id,
        OLD.department,
        OLD.transaction_type,
        OLD.original_payment_id,
        OLD.amount,
        OLD.currency,
        OLD.payment_method,
        OLD.transaction_reference,
        OLD.payment_date,
        OLD.recording_notes,
        OLD.reversal_reason,
        OLD.recorded_by,
        OLD.created_at
    ) THEN
        RAISE EXCEPTION
            'Original payment information is immutable.'
            USING ERRCODE = '23514';
    END IF;

    IF OLD.transaction_type = 'reversal'
        OR OLD.verification_status <>
            'pending_verification'
    THEN
        RAISE EXCEPTION
            'Finalised financial records cannot be modified.'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.verification_status NOT IN (
        'verified',
        'rejected'
    ) THEN
        RAISE EXCEPTION
            'Invalid payment verification transition.'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.verified_by = OLD.recorded_by THEN
        RAISE EXCEPTION
            'Payments require independent verification.'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.verified_at > clock_timestamp() THEN
        RAISE EXCEPTION
            'Verification date cannot be in the future.'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;

END;
$function$;

CREATE OR REPLACE FUNCTION private.guard_service_request()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_quotation public.quotations%ROWTYPE;
    v_net_paid numeric;
BEGIN
    PERFORM private.lock_service_integrity();

    IF TG_OP = 'UPDATE' AND NEW.customer_id IS DISTINCT FROM OLD.customer_id
        AND private.is_service_merge_transfer(OLD.customer_id, NEW.customer_id) THEN
        IF (to_jsonb(NEW) - ARRAY['customer_id','updated_at']) IS DISTINCT FROM
           (to_jsonb(OLD) - ARRAY['customer_id','updated_at']) THEN
            RAISE EXCEPTION 'Merge may only transfer customer identity.' USING ERRCODE = '23514';
        END IF;
        RETURN NEW;
    END IF;


    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION
            'Service request records cannot be deleted.'
            USING ERRCODE = '23514';
    END IF;

    IF TG_OP = 'INSERT' THEN

        IF NEW.status <> 'submitted' THEN
            RAISE EXCEPTION
                'New service requests must begin as submitted.'
                USING ERRCODE = '23514';
        END IF;

        IF NEW.source = 'public_form'
            AND (
                NEW.customer_id IS NOT NULL
                OR NEW.assigned_to IS NOT NULL
                OR NEW.customer_registration_request_id
                    IS NOT NULL
                OR NEW.reviewed_by IS NOT NULL
                OR NEW.reviewed_at IS NOT NULL
            )
        THEN
            RAISE EXCEPTION
                'Public requests must await authorised review.'
                USING ERRCODE = '23514';
        END IF;

        IF NEW.customer_id IS NOT NULL
            AND NOT private.service_customer_is_eligible(
                NEW.customer_id,
                NEW.department
            )
        THEN
            RAISE EXCEPTION
                'Linked customer is not eligible.'
                USING ERRCODE = '23514';
        END IF;

        RETURN NEW;

    END IF;

    -- Protect original submission identity.

    IF ROW(
        NEW.id,
        NEW.request_reference,
        NEW.submission_id,
        NEW.department,
        NEW.service_id,
        NEW.source,
        NEW.form_template,
        NEW.form_version,
        NEW.created_by,
        NEW.created_at,
        NEW.privacy_notice_version,
        NEW.privacy_acknowledged_at,
        NEW.submitted_customer_type,
        NEW.submitted_full_name,
        NEW.submitted_organisation_name,
        NEW.submitted_email,
        NEW.submitted_phone
    ) IS DISTINCT FROM ROW(
        OLD.id,
        OLD.request_reference,
        OLD.submission_id,
        OLD.department,
        OLD.service_id,
        OLD.source,
        OLD.form_template,
        OLD.form_version,
        OLD.created_by,
        OLD.created_at,
        OLD.privacy_notice_version,
        OLD.privacy_acknowledged_at,
        OLD.submitted_customer_type,
        OLD.submitted_full_name,
        OLD.submitted_organisation_name,
        OLD.submitted_email,
        OLD.submitted_phone
    ) THEN
        RAISE EXCEPTION
            'Original service request identity is immutable.'
            USING ERRCODE = '23514';
    END IF;

    -- Prevent ordinary customer reassignment after
    -- quotation records have been created.
    -- Controlled customer merge integration follows.

    IF NEW.customer_id IS DISTINCT FROM OLD.customer_id
    THEN

        IF EXISTS (
            SELECT 1
            FROM public.quotations q
            WHERE q.service_request_id = OLD.id
        ) THEN
            RAISE EXCEPTION
                'Customer cannot be reassigned after quotation creation.'
                USING ERRCODE = '23514';
        END IF;

        IF NEW.customer_id IS NOT NULL
            AND NOT private.service_customer_is_eligible(
                NEW.customer_id,
                NEW.department
            )
        THEN
            RAISE EXCEPTION
                'Linked customer is not eligible.'
                USING ERRCODE = '23514';
        END IF;

    END IF;

    -- Protect terminal operational records.

    IF OLD.status IN (
        'closed',
        'rejected',
        'cancelled'
    ) THEN

        IF NEW.status <> 'under_review'
            OR NOT private.has_service_permission(
                'services.requests.reopen',
                OLD.department
            )
            OR NEW.status_reason IS NULL
        THEN
            RAISE EXCEPTION
                'Terminal requests require authorised reopening.'
                USING ERRCODE = '23514';
        END IF;

        -- Post-acceptance reopening requires a separate
        -- commercial adjustment workflow, deferred in MVP.

        IF EXISTS (
            SELECT 1
            FROM public.quotations q
            WHERE q.service_request_id = OLD.id
            AND q.status = 'accepted'
        ) THEN
            RAISE EXCEPTION
                'Requests with accepted quotations cannot be reopened through ordinary review.'
                USING ERRCODE = '23514';
        END IF;

    END IF;

    -- Controlled status transition matrix.

    IF NEW.status IS DISTINCT FROM OLD.status THEN

        IF NOT (
            CASE OLD.status

                WHEN 'submitted' THEN
                    NEW.status IN (
                        'under_review',
                        'rejected',
                        'cancelled'
                    )

                WHEN 'under_review' THEN
                    NEW.status IN (
                        'awaiting_customer',
                        'quotation_pending',
                        'rejected',
                        'cancelled'
                    )

                WHEN 'awaiting_customer' THEN
                    NEW.status IN (
                        'under_review',
                        'quotation_pending',
                        'rejected',
                        'cancelled'
                    )

                WHEN 'quotation_pending' THEN
                    NEW.status IN (
                        'under_review',
                        'awaiting_customer',
                        'quoted',
                        'rejected',
                        'cancelled'
                    )

                WHEN 'quoted' THEN
                    NEW.status IN (
                        'quotation_pending',
                        'awaiting_customer',
                        'accepted',
                        'rejected',
                        'cancelled'
                    )

                WHEN 'accepted' THEN
                    NEW.status IN (
                        'in_progress',
                        'on_hold'
                    )

                WHEN 'in_progress' THEN
                    NEW.status IN (
                        'on_hold',
                        'completed'
                    )

                WHEN 'on_hold' THEN
                    NEW.status IN (
                        'in_progress'
                    )

                WHEN 'completed' THEN
                    NEW.status = 'closed'

                WHEN 'closed' THEN
                    NEW.status = 'under_review'

                WHEN 'rejected' THEN
                    NEW.status = 'under_review'

                WHEN 'cancelled' THEN
                    NEW.status = 'under_review'

                ELSE false

            END
        ) THEN
            RAISE EXCEPTION
                'Invalid service request status transition.'
                USING ERRCODE = '23514';
        END IF;

    END IF;

    -- Protect the request requirements after acceptance.

    IF OLD.status IN (
        'accepted',
        'in_progress',
        'on_hold',
        'completed',
        'closed'
    ) THEN

        IF ROW(
            NEW.description,
            NEW.request_details,
            NEW.delivery_mode,
            NEW.delivery_state,
            NEW.delivery_city,
            NEW.preferred_date,
            NEW.estimated_budget
        ) IS DISTINCT FROM ROW(
            OLD.description,
            OLD.request_details,
            OLD.delivery_mode,
            OLD.delivery_state,
            OLD.delivery_city,
            OLD.preferred_date,
            OLD.estimated_budget
        ) THEN
            RAISE EXCEPTION
                'Accepted service requirements cannot be overwritten.'
                USING ERRCODE = '23514';
        END IF;

    END IF;

    -- Eligibility is required for commercial progression.

    IF NEW.status IN (
        'quotation_pending',
        'quoted',
        'accepted',
        'in_progress'
    ) THEN

        IF NOT private.service_customer_is_eligible(
            NEW.customer_id,
            NEW.department
        ) THEN
            RAISE EXCEPTION
                'An eligible canonical customer is required.'
                USING ERRCODE = '23514';
        END IF;

    END IF;

    -- Quoted requests require an issued quotation.

    IF NEW.status = 'quoted' THEN

        IF NOT EXISTS (
            SELECT 1
            FROM public.quotations q
            WHERE q.service_request_id = NEW.id
            AND q.status = 'issued'
        ) THEN
            RAISE EXCEPTION
                'An issued quotation is required.'
                USING ERRCODE = '23514';
        END IF;

    END IF;

    -- Commercial execution requires an accepted quotation.

    IF NEW.status IN (
        'accepted',
        'in_progress',
        'on_hold',
        'completed',
        'closed'
    ) THEN

        SELECT *
        INTO v_quotation
        FROM public.quotations q
        WHERE q.service_request_id = NEW.id
        AND q.status = 'accepted';

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'An accepted quotation is required.'
                USING ERRCODE = '23514';
        END IF;

        v_net_paid :=
            private.service_quotation_net_paid(
                v_quotation.id
            );

        IF NEW.status = 'in_progress'
            AND v_net_paid <
                v_quotation.required_initial_payment
        THEN
            RAISE EXCEPTION
                'Required initial payment has not been satisfied.'
                USING ERRCODE = '23514';
        END IF;

        IF NEW.status = 'closed'
            AND v_net_paid IS DISTINCT FROM
                v_quotation.total_amount
        THEN
            RAISE EXCEPTION
                'Outstanding financial obligations prevent closure.'
                USING ERRCODE = '23514';
        END IF;

    END IF;

    -- Prevent ordinary cancellation or rejection of
    -- requests containing an accepted quotation.

    IF NEW.status IN ('rejected', 'cancelled')
        AND EXISTS (
            SELECT 1
            FROM public.quotations q
            WHERE q.service_request_id = NEW.id
            AND q.status = 'accepted'
        )
    THEN
        RAISE EXCEPTION
            'Accepted commercial obligations cannot be cancelled through ordinary request transitions.'
            USING ERRCODE = '23514';
    END IF;

    -- Protect completion and closure metadata.

    IF OLD.completed_at IS NOT NULL
        AND NEW.completed_at IS DISTINCT FROM
            OLD.completed_at
    THEN
        RAISE EXCEPTION
            'Recorded completion timestamp is immutable.'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.completed_at IS NOT NULL
        AND (
            NEW.status NOT IN ('completed', 'closed')
            OR NEW.completed_at > clock_timestamp()
        )
    THEN
        RAISE EXCEPTION
            'Invalid service completion metadata.'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.closed_at IS NOT NULL
        AND (
            NEW.status <> 'closed'
            OR NEW.closed_at > clock_timestamp()
            OR NEW.closed_at < NEW.completed_at
        )
    THEN
        RAISE EXCEPTION
            'Invalid service closure metadata.'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;

END;
$function$;

CREATE OR REPLACE FUNCTION public.merge_customers(
    p_primary_customer_id UUID,
    p_duplicate_customer_id UUID,
    p_primary_expected_updated_at TIMESTAMPTZ,
    p_duplicate_expected_updated_at TIMESTAMPTZ,
    p_transfer_departments TEXT[],
    p_reason TEXT
)
RETURNS UUID
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_actor_id UUID;
    v_service_requests_transferred integer := 0;
    v_service_payments_transferred integer := 0;

    v_primary public.customers%ROWTYPE;
    v_duplicate public.customers%ROWTYPE;

    v_department TEXT;
    v_reason TEXT;

    v_enquiries_transferred INTEGER := 0;
    v_registrations_transferred INTEGER := 0;
    v_merge_references_updated INTEGER := 0;
    v_departments_deactivated INTEGER := 0;

BEGIN

    -- =================================================
    -- 1. AUTHORISATION
    -- =================================================

    IF NOT private.is_super_admin() THEN
        RAISE EXCEPTION
            'Customer merging is not authorised.'
            USING ERRCODE = '42501';
    END IF;

    v_actor_id := auth.uid();


    -- =================================================
    -- 2. VALIDATE MERGE PARAMETERS
    -- =================================================

    IF p_primary_customer_id IS NULL
        OR p_duplicate_customer_id IS NULL
        OR p_primary_customer_id = p_duplicate_customer_id
    THEN
        RAISE EXCEPTION
            'Two distinct customer records are required.'
            USING ERRCODE = '22023';
    END IF;


    v_reason := lower(btrim(p_reason));

    IF v_reason IS NULL
        OR v_reason NOT IN (
            'verified_same_individual',
            'verified_same_organisation',
            'verified_duplicate_registration',
            'verified_administrative_duplicate'
        )
    THEN
        RAISE EXCEPTION
            'A valid duplicate verification reason is required.'
            USING ERRCODE = '22023';
    END IF;


    -- An empty array is valid and means that no
    -- additional departments should be transferred.
    -- NULL is rejected to require explicit selection.

    IF p_transfer_departments IS NULL THEN
        RAISE EXCEPTION
            'Departmental transfer selection is required.'
            USING ERRCODE = '22023';
    END IF;


    IF cardinality(p_transfer_departments) > 5
        OR EXISTS (
            SELECT 1
            FROM unnest(p_transfer_departments) AS d(department)
            WHERE d.department IS NULL
            OR d.department NOT IN (
                'academy',
                'professional_services',
                'it_solutions',
                'find_an_expert',
                'finance'
            )
        )
    THEN
        RAISE EXCEPTION
            'Invalid departmental transfer selection.'
            USING ERRCODE = '22023';
    END IF;


    IF cardinality(p_transfer_departments) <>
        (
            SELECT COUNT(DISTINCT d.department)
            FROM unnest(p_transfer_departments) AS d(department)
        )
    THEN
        RAISE EXCEPTION
            'Repeated departmental selections are not allowed.'
            USING ERRCODE = '22023';
    END IF;


    -- =================================================
    -- 3. SERIALISE MERGE OPERATIONS
    -- =================================================

    -- Prevent overlapping merge operations from
    -- creating inconsistent merge relationships.

    PERFORM private.lock_academy_integrity();
    PERFORM private.lock_service_integrity();


    -- Lock both customer records in a consistent order.

    PERFORM c.id
    FROM public.customers AS c
    WHERE c.id IN (
        p_primary_customer_id,
        p_duplicate_customer_id
    )
    ORDER BY c.id
    FOR UPDATE;


    SELECT *
    INTO v_primary
    FROM public.customers
    WHERE id = p_primary_customer_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Primary customer record not found.'
            USING ERRCODE = 'P0002';
    END IF;


    SELECT *
    INTO v_duplicate
    FROM public.customers
    WHERE id = p_duplicate_customer_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Duplicate customer record not found.'
            USING ERRCODE = 'P0002';
    END IF;


    -- =================================================
    -- 4. VERIFY CUSTOMER ELIGIBILITY
    -- =================================================

    IF v_primary.status = 'archived'
        OR v_primary.merged_into_customer_id IS NOT NULL
    THEN
        RAISE EXCEPTION
            'The primary customer must be an unmerged, non-archived record.'
            USING ERRCODE = '22023';
    END IF;


    IF v_duplicate.merged_into_customer_id IS NOT NULL THEN
        RAISE EXCEPTION
            'This duplicate has already been merged.'
            USING ERRCODE = '22023';
    END IF;


    IF v_primary.customer_type
        IS DISTINCT FROM v_duplicate.customer_type
    THEN
        RAISE EXCEPTION
            'Customer types must match before merging.'
            USING ERRCODE = '22023';
    END IF;


    -- Prevent merging records changed since review.

    IF p_primary_expected_updated_at IS NULL
        OR p_duplicate_expected_updated_at IS NULL
        OR v_primary.updated_at
            IS DISTINCT FROM p_primary_expected_updated_at
        OR v_duplicate.updated_at
            IS DISTINCT FROM p_duplicate_expected_updated_at
    THEN
        RAISE EXCEPTION
            'Customer information has changed. Reload both records.'
            USING ERRCODE = '40001';
    END IF;


    -- =================================================
    -- 5. VALIDATE DEPARTMENTAL TRANSFERS
    -- =================================================

    -- Only active relationships belonging to the
    -- duplicate customer may be selected for transfer.

    IF EXISTS (
        SELECT 1
        FROM unnest(p_transfer_departments) AS d(department)
        WHERE NOT EXISTS (
            SELECT 1
            FROM public.customer_departments AS cd
            WHERE cd.customer_id = p_duplicate_customer_id
            AND cd.department = d.department
            AND cd.is_active = true
        )
    )
    THEN
        RAISE EXCEPTION
            'Selected departments must belong to active duplicate relationships.'
            USING ERRCODE = '22023';
    END IF;


    -- =================================================
    -- 6. TRANSFER APPROVED DEPARTMENTAL RELATIONSHIPS
    -- =================================================

    FOREACH v_department IN ARRAY p_transfer_departments
    LOOP

        -- Reuse the existing controlled assignment
        -- function and its transactional audit logging.

        PERFORM public.assign_customer_department(
            p_primary_customer_id,
            v_department
        );

    END LOOP;


    -- =================================================
    -- 7. TRANSFER LINKED CONTACT ENQUIRIES
    -- =================================================

    -- Transfer service identities before registration links and deactivation.
    -- Require eligible target membership for unresolved obligations.
    IF EXISTS (
        SELECT 1 FROM (SELECT 'professional_services'::text AS department UNION ALL SELECT 'it_solutions') d
        WHERE private.service_customer_has_obligations(p_duplicate_customer_id,d.department)
          AND NOT private.service_customer_is_eligible(p_primary_customer_id,d.department)
    ) THEN
        RAISE EXCEPTION 'Retained customer needs active membership for unresolved service obligations.' USING ERRCODE = '23514';
    END IF;
    -- Do not silently transfer inconsistent or non-approved registration links.
    IF EXISTS (
        SELECT 1 FROM public.service_requests r
        JOIN public.customer_registration_requests cr ON cr.id=r.customer_registration_request_id
        WHERE (r.customer_id=p_duplicate_customer_id OR cr.customer_id=p_duplicate_customer_id)
          AND (cr.status <> 'approved' OR (r.customer_id IS NOT NULL AND cr.customer_id IS DISTINCT FROM r.customer_id))
    ) THEN
        RAISE EXCEPTION 'Resolve service registration identity links before merging.' USING ERRCODE = '23514';
    END IF;
    INSERT INTO private.service_merge_context(transaction_id,source_customer,target_customer)
    VALUES (pg_catalog.txid_current(),p_duplicate_customer_id,p_primary_customer_id);
    SET CONSTRAINTS public.service_payments_original_fkey DEFERRED;
    UPDATE public.service_requests SET customer_id=p_primary_customer_id WHERE customer_id=p_duplicate_customer_id;
    GET DIAGNOSTICS v_service_requests_transferred = ROW_COUNT;
    UPDATE public.service_payments SET customer_id=p_primary_customer_id WHERE customer_id=p_duplicate_customer_id;
    GET DIAGNOSTICS v_service_payments_transferred = ROW_COUNT;
    SET CONSTRAINTS public.service_payments_original_fkey IMMEDIATE;
    IF EXISTS (SELECT 1 FROM public.service_payment_allocations a JOIN public.service_payments p ON p.id=a.payment_id JOIN public.quotations q ON q.id=a.quotation_id JOIN public.service_requests r ON r.id=q.service_request_id WHERE p.customer_id IS DISTINCT FROM r.customer_id OR p.department IS DISTINCT FROM r.department) THEN
        RAISE EXCEPTION 'Service allocation identity reconciliation failed.' USING ERRCODE = '23514';
    END IF;
    DELETE FROM private.service_merge_context WHERE transaction_id=pg_catalog.txid_current();

    UPDATE public.contact_enquiries
    SET
        customer_id = p_primary_customer_id,
        updated_by = v_actor_id
    WHERE customer_id = p_duplicate_customer_id;

    GET DIAGNOSTICS
        v_enquiries_transferred = ROW_COUNT;


    -- =================================================
    -- 8. TRANSFER LINKED REGISTRATION REQUESTS
    -- =================================================

    UPDATE public.customer_registration_requests
    SET customer_id = p_primary_customer_id
    WHERE customer_id = p_duplicate_customer_id
    AND status = 'approved';

    GET DIAGNOSTICS
        v_registrations_transferred = ROW_COUNT;


    -- =================================================
    -- 9. RECONCILE PREVIOUS MERGE REFERENCES
    -- =================================================

    -- If older duplicates point to the customer being
    -- merged, redirect them to the retained customer.

    UPDATE public.customers
    SET
        merged_into_customer_id = p_primary_customer_id,
        updated_by = v_actor_id
    WHERE merged_into_customer_id = p_duplicate_customer_id;

    GET DIAGNOSTICS
        v_merge_references_updated = ROW_COUNT;


    -- =================================================
    -- 10. DEACTIVATE DUPLICATE RELATIONSHIPS
    -- =================================================

    FOR v_department IN

        SELECT cd.department
        FROM public.customer_departments AS cd
        WHERE cd.customer_id = p_duplicate_customer_id
        AND cd.is_active = true
        ORDER BY cd.department

    LOOP

        PERFORM public.deactivate_customer_department(
            p_duplicate_customer_id,
            v_department
        );

        v_departments_deactivated :=
            v_departments_deactivated + 1;

    END LOOP;


    -- =================================================
    -- 11. ARCHIVE THE DUPLICATE
    -- =================================================

    UPDATE public.customers
    SET
        status = 'archived',
        archived_at = COALESCE(archived_at, now()),
        archived_by = COALESCE(archived_by, v_actor_id),
        merged_into_customer_id = p_primary_customer_id,
        updated_by = v_actor_id
    WHERE id = p_duplicate_customer_id;


    -- Refresh the retained customer's modification
    -- timestamp through the existing update trigger.

    UPDATE public.customers
    SET updated_by = v_actor_id
    WHERE id = p_primary_customer_id;


    -- =================================================
    -- 12. RECORD THE MERGE
    -- =================================================

    PERFORM private.write_audit_log(
        'CUSTOMER_MERGED',
        'customer',
        p_primary_customer_id,
        jsonb_build_object(

            'primary_customer_id',
                p_primary_customer_id,

            'primary_customer_reference',
                v_primary.customer_reference,

            'duplicate_customer_id',
                p_duplicate_customer_id,

            'duplicate_customer_reference',
                v_duplicate.customer_reference,

            'reason',
                v_reason,

            'approved_departments',
                to_jsonb(p_transfer_departments),

            'duplicate_departments_deactivated',
                v_departments_deactivated,

            'enquiries_transferred',
                v_enquiries_transferred,

            'registrations_transferred',
                v_registrations_transferred,

            'previous_merge_references_updated',
                v_merge_references_updated,

            'service_requests_transferred', v_service_requests_transferred,
            'service_payments_transferred', v_service_payments_transferred,
            'duplicate_status',
                'archived'

        )
    );


    RETURN p_primary_customer_id;

END;
$$;

REVOKE ALL ON FUNCTION public.merge_customers(uuid,uuid,timestamptz,timestamptz,text[],text) FROM PUBLIC, anon, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.merge_customers(uuid,uuid,timestamptz,timestamptz,text[],text) TO authenticated;
COMMIT;
