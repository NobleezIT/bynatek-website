
BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- SERVICE EXECUTION AND SETTLEMENT INTEGRITY
-- =====================================================

-- 1. Protect service request identity and transitions.

CREATE FUNCTION private.guard_service_request()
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


-- 2. Reconcile request and quotation statuses at
-- transaction completion.

CREATE FUNCTION private.check_service_request_commercial_state()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_request_id uuid;
    v_request public.service_requests%ROWTYPE;
    v_quotation public.quotations%ROWTYPE;
    v_has_issued boolean;
    v_has_accepted boolean;
    v_net_paid numeric;
BEGIN
    PERFORM private.lock_service_integrity();

    IF TG_TABLE_NAME = 'service_requests' THEN

        v_request_id := NEW.id;

    ELSIF TG_TABLE_NAME = 'quotations' THEN

        v_request_id := NEW.service_request_id;

    ELSE

        SELECT q.service_request_id
        INTO v_request_id
        FROM public.quotations q
        WHERE q.id = NEW.quotation_id;

    END IF;

    SELECT *
    INTO v_request
    FROM public.service_requests
    WHERE id = v_request_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Commercial state request does not exist.'
            USING ERRCODE = '23503';
    END IF;

    SELECT EXISTS (
        SELECT 1
        FROM public.quotations q
        WHERE q.service_request_id = v_request.id
        AND q.status = 'issued'
    )
    INTO v_has_issued;

    SELECT *
    INTO v_quotation
    FROM public.quotations q
    WHERE q.service_request_id = v_request.id
    AND q.status = 'accepted';

    v_has_accepted := FOUND;

    -- Issued quotations and quoted requests must agree.

    IF v_has_issued IS DISTINCT FROM
        (v_request.status = 'quoted')
    THEN
        RAISE EXCEPTION
            'Request and issued quotation statuses are inconsistent.'
            USING ERRCODE = '23514';
    END IF;

    -- Accepted quotations and commercial request
    -- statuses must agree.

    IF v_has_accepted IS DISTINCT FROM
        (
            v_request.status IN (
                'accepted',
                'in_progress',
                'on_hold',
                'completed',
                'closed'
            )
        )
    THEN
        RAISE EXCEPTION
            'Request and accepted quotation statuses are inconsistent.'
            USING ERRCODE = '23514';
    END IF;

    IF v_has_accepted THEN

        v_net_paid :=
            private.service_quotation_net_paid(
                v_quotation.id
            );

        -- Reversals must not leave an active service
        -- below its initial payment requirement.

        IF v_request.status = 'in_progress'
            AND v_net_paid <
                v_quotation.required_initial_payment
        THEN
            RAISE EXCEPTION
                'Active service has an initial payment shortfall.'
                USING ERRCODE = '23514';
        END IF;

        -- Reversals must not leave closed services
        -- with outstanding balances.

        IF v_request.status = 'closed'
            AND v_net_paid IS DISTINCT FROM
                v_quotation.total_amount
        THEN
            RAISE EXCEPTION
                'Closed service must remain fully settled.'
                USING ERRCODE = '23514';
        END IF;

    END IF;

    RETURN NULL;

END;
$function$;


-- 3. Protect append-only operational notes.

CREATE FUNCTION private.guard_service_request_note()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
    PERFORM private.lock_service_integrity();

    IF TG_OP <> 'INSERT' THEN
        RAISE EXCEPTION
            'Operational notes are append-only records.'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;

END;
$function$;


-- 4. Install immediate protection triggers.

CREATE TRIGGER service_requests_integrity_guard
    BEFORE INSERT OR UPDATE OR DELETE
    ON public.service_requests
    FOR EACH ROW
    EXECUTE FUNCTION private.guard_service_request();

CREATE TRIGGER service_request_notes_integrity_guard
    BEFORE INSERT OR UPDATE OR DELETE
    ON public.service_request_notes
    FOR EACH ROW
    EXECUTE FUNCTION
        private.guard_service_request_note();


-- 5. Install deferred commercial reconciliation.

CREATE CONSTRAINT TRIGGER
    service_requests_commercial_reconciliation
    AFTER INSERT OR UPDATE
    ON public.service_requests
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW
    EXECUTE FUNCTION
        private.check_service_request_commercial_state();

CREATE CONSTRAINT TRIGGER
    quotations_commercial_reconciliation
    AFTER INSERT OR UPDATE
    ON public.quotations
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW
    EXECUTE FUNCTION
        private.check_service_request_commercial_state();

CREATE CONSTRAINT TRIGGER
    service_allocations_commercial_reconciliation
    AFTER INSERT
    ON public.service_payment_allocations
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW
    EXECUTE FUNCTION
        private.check_service_request_commercial_state();


-- 6. Restrict direct function execution.

REVOKE ALL ON FUNCTION
    private.guard_service_request(),
    private.check_service_request_commercial_state(),
    private.guard_service_request_note()
FROM PUBLIC, anon, authenticated,
     service_role, bynatek_enquiry_gateway;


COMMENT ON FUNCTION private.guard_service_request()
IS
    'Protects service request identity, transitions and commercial progression.';

COMMENT ON FUNCTION
    private.check_service_request_commercial_state()
IS
    'Reconciles request, quotation and financial states before transaction completion.';

COMMENT ON FUNCTION private.guard_service_request_note()
IS
    'Protects append-only operational notes.';

COMMIT;
