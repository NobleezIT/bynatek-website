
BEGIN;

CREATE TABLE public.service_request_notes (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),

    service_request_id uuid NOT NULL
        REFERENCES public.service_requests(id)
        ON DELETE RESTRICT,

    note_type text NOT NULL DEFAULT 'general'
        CHECK (
            note_type IN (
                'general',
                'assessment',
                'customer_communication',
                'status_change',
                'delivery_update',
                'completion'
            )
        ),

    note text NOT NULL
        CHECK (
            char_length(btrim(note))
                BETWEEN 1 AND 5000
        ),

    created_by uuid NOT NULL
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX service_request_notes_request_idx
    ON public.service_request_notes(
        service_request_id,
        created_at DESC
    );

CREATE INDEX service_request_notes_actor_idx
    ON public.service_request_notes(created_by);

ALTER TABLE public.service_request_notes
    ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.service_request_notes
    FROM PUBLIC, anon, authenticated,
         service_role, bynatek_enquiry_gateway;

COMMENT ON TABLE public.service_request_notes IS
    'Restricted operational notes; append-only through authorised staff operations.';

COMMIT;
