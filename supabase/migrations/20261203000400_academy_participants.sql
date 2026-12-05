
BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- STEP 21.4.2 - ACADEMY PARTICIPANTS
-- =====================================================

CREATE TABLE public.academy_participants (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    participant_reference TEXT NOT NULL UNIQUE,

    customer_id UUID NOT NULL
        REFERENCES public.customers(id)
        ON DELETE RESTRICT,

    individual_customer_id UUID
        REFERENCES public.customers(id)
        ON DELETE RESTRICT,

    participant_type TEXT NOT NULL,

    participant_name TEXT,

    age_group TEXT NOT NULL,

    guardian_relationship TEXT,

    is_active BOOLEAN NOT NULL DEFAULT true,

    created_by UUID NOT NULL
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    deactivated_by UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    deactivated_at TIMESTAMPTZ,

    deactivation_reason TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT academy_participants_reference_valid
        CHECK (
            char_length(participant_reference)
                BETWEEN 3 AND 60
            AND participant_reference
                ~ '^[A-Z0-9]+(-[A-Z0-9]+)*$'
        ),

    CONSTRAINT academy_participants_type_valid
        CHECK (
            participant_type IN (
                'individual',
                'guardian_assisted',
                'corporate'
            )
        ),

    CONSTRAINT academy_participants_age_group_valid
        CHECK (
            age_group IN (
                'under_13',
                '13_to_17',
                'adult'
            )
        ),

    CONSTRAINT academy_participants_name_valid
        CHECK (
            participant_name IS NULL
            OR (
                participant_name = btrim(participant_name)
                AND char_length(participant_name)
                    BETWEEN 1 AND 150
            )
        ),

    CONSTRAINT academy_participants_guardian_valid
        CHECK (
            guardian_relationship IS NULL
            OR char_length(btrim(guardian_relationship))
                BETWEEN 1 AND 100
        ),

    -- A participant with a canonical individual
    -- customer record does not duplicate their name.

    CONSTRAINT academy_participants_identity_valid
        CHECK (
            (
                individual_customer_id IS NOT NULL
                AND participant_name IS NULL
            )
            OR (
                individual_customer_id IS NULL
                AND participant_name IS NOT NULL
            )
        ),

    CONSTRAINT academy_participants_individual_valid
        CHECK (
            participant_type <> 'individual'
            OR (
                individual_customer_id IS NOT NULL
                AND individual_customer_id = customer_id
                AND age_group = 'adult'
                AND guardian_relationship IS NULL
            )
        ),

    CONSTRAINT academy_participants_minor_valid
        CHECK (
            (
                participant_type = 'guardian_assisted'
                AND age_group IN ('under_13', '13_to_17')
                AND individual_customer_id IS NULL
                AND participant_name IS NOT NULL
                AND guardian_relationship IS NOT NULL
            )
            OR (
                participant_type <> 'guardian_assisted'
                AND age_group = 'adult'
                AND guardian_relationship IS NULL
            )
        ),

    CONSTRAINT academy_participants_corporate_valid
        CHECK (
            participant_type <> 'corporate'
            OR (
                individual_customer_id IS NULL
                OR individual_customer_id <> customer_id
            )
        ),

    CONSTRAINT academy_participants_activation_valid
        CHECK (
            (
                is_active = true
                AND deactivated_by IS NULL
                AND deactivated_at IS NULL
                AND deactivation_reason IS NULL
            )
            OR (
                is_active = false
                AND deactivated_by IS NOT NULL
                AND deactivated_at IS NOT NULL
                AND deactivation_reason IS NOT NULL
                AND char_length(btrim(deactivation_reason))
                    BETWEEN 1 AND 2000
            )
        )
);

-- A canonical individual customer can have only
-- one participant identity for a given responsible
-- customer, including inactive historical records.

CREATE UNIQUE INDEX academy_participants_identity_uidx
    ON public.academy_participants (
        customer_id,
        individual_customer_id
    )
    WHERE individual_customer_id IS NOT NULL;

CREATE INDEX academy_participants_customer_idx
    ON public.academy_participants(customer_id);

CREATE INDEX academy_participants_individual_idx
    ON public.academy_participants(individual_customer_id);

CREATE INDEX academy_participants_active_idx
    ON public.academy_participants(customer_id, is_active);

CREATE INDEX academy_participants_created_by_idx
    ON public.academy_participants(created_by);

CREATE INDEX academy_participants_deactivated_by_idx
    ON public.academy_participants(deactivated_by);

CREATE TRIGGER academy_participants_updated_at
    BEFORE UPDATE ON public.academy_participants
    FOR EACH ROW
    EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.academy_participants
    ENABLE ROW LEVEL SECURITY;

REVOKE ALL PRIVILEGES
    ON TABLE public.academy_participants
    FROM PUBLIC, anon, authenticated,
         service_role, bynatek_enquiry_gateway;

COMMENT ON TABLE public.academy_participants IS
    'Academy learner identities linked to the canonical Bynatek customer directory.';

COMMENT ON COLUMN public.academy_participants.customer_id IS
    'Responsible customer, guardian or sponsoring organisation.';

COMMENT ON COLUMN public.academy_participants.individual_customer_id IS
    'Existing canonical individual customer identity where applicable.';

COMMENT ON COLUMN public.academy_participants.participant_name IS
    'Learner name only when no canonical individual customer identity is linked.';

COMMIT;
