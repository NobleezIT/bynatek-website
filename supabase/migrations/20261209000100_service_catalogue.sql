BEGIN;
CREATE TABLE public.service_categories (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 department text NOT NULL CHECK (department IN ('professional_services','it_solutions')),
 name text NOT NULL CHECK (name = trim(name) AND char_length(name) BETWEEN 2 AND 120),
 slug text NOT NULL CHECK (char_length(slug) BETWEEN 2 AND 160 AND slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
 description text CHECK (char_length(description) <= 2000),
 display_order integer NOT NULL DEFAULT 0 CHECK (display_order >= 0),
 is_active boolean NOT NULL DEFAULT true,
 created_by uuid REFERENCES public.staff_profiles(id) ON DELETE RESTRICT,
 created_at timestamptz NOT NULL DEFAULT now(),
 updated_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE (department,slug), UNIQUE (id,department)
);
CREATE UNIQUE INDEX service_categories_name_idx ON public.service_categories(department,lower(name));
CREATE TABLE public.service_catalog (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 category_id uuid NOT NULL,
 department text NOT NULL CHECK (department IN ('professional_services','it_solutions')),
 name text NOT NULL CHECK (name = trim(name) AND char_length(name) BETWEEN 2 AND 200),
 slug text NOT NULL CHECK (char_length(slug) BETWEEN 2 AND 160 AND slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
 description text NOT NULL CHECK (char_length(trim(description)) BETWEEN 1 AND 5000),
 features text[] NOT NULL DEFAULT ARRAY[]::text[] CHECK (cardinality(features) <= 50 AND array_position(features,NULL) IS NULL),
 form_template text NOT NULL CHECK (form_template IN ('data-analytics','research-support','business-registration','business-consultancy','computer-support','networking','web-solutions','it-consultancy')),
 form_version integer NOT NULL DEFAULT 1 CHECK (form_version > 0),
 delivery_modes text[] NOT NULL DEFAULT ARRAY['remote','onsite']::text[] CHECK (delivery_modes IN (ARRAY['remote']::text[],ARRAY['onsite']::text[],ARRAY['remote','onsite']::text[])),
 status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','published','archived')),
 display_order integer NOT NULL DEFAULT 0 CHECK (display_order >= 0),
 published_at timestamptz,
 published_by uuid REFERENCES public.staff_profiles(id) ON DELETE RESTRICT,
 created_by uuid REFERENCES public.staff_profiles(id) ON DELETE RESTRICT,
 created_at timestamptz NOT NULL DEFAULT now(),
 updated_at timestamptz NOT NULL DEFAULT now(),
 FOREIGN KEY (category_id,department) REFERENCES public.service_categories(id,department) ON DELETE RESTRICT,
 UNIQUE (department,slug), UNIQUE (id,department),
 CHECK ((published_at IS NULL) = (published_by IS NULL)),
 CHECK (status <> 'published' OR published_at IS NOT NULL)
);
CREATE INDEX service_catalog_category_idx ON public.service_catalog(category_id,department);
CREATE INDEX service_catalog_display_idx ON public.service_catalog(department,status,display_order);
CREATE TRIGGER service_categories_updated_at BEFORE UPDATE ON public.service_categories FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER service_catalog_updated_at BEFORE UPDATE ON public.service_catalog FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
ALTER TABLE public.service_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.service_catalog ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.service_categories, public.service_catalog FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
COMMENT ON COLUMN public.service_catalog.created_by IS 'NULL for migration-seeded records; controlled staff operations must record actor.';
COMMENT ON COLUMN public.service_categories.created_by IS 'NULL for migration-seeded records; controlled staff operations must record actor.';
COMMIT;
