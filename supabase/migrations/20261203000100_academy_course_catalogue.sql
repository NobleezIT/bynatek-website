
BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- STEP 21.4.1 - ACADEMY COURSE CATALOGUE
-- =====================================================


-- =====================================================
-- 1. COURSE CATEGORIES
-- =====================================================

CREATE TABLE public.course_categories (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    name TEXT NOT NULL,

    slug TEXT NOT NULL UNIQUE,

    description TEXT,

    display_order INTEGER NOT NULL DEFAULT 0,

    is_active BOOLEAN NOT NULL DEFAULT true,

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT course_categories_name_valid
        CHECK (
            char_length(trim(name)) BETWEEN 2 AND 120
            AND name = trim(name)
        ),

    CONSTRAINT course_categories_slug_valid
        CHECK (
            char_length(slug) BETWEEN 2 AND 160
            AND slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'
        ),

    CONSTRAINT course_categories_description_valid
        CHECK (
            description IS NULL
            OR char_length(description) <= 2000
        ),

    CONSTRAINT course_categories_display_order_valid
        CHECK (display_order >= 0)
);

CREATE UNIQUE INDEX course_categories_name_unique_idx
    ON public.course_categories (lower(name));

CREATE INDEX course_categories_display_idx
    ON public.course_categories (
        is_active,
        display_order,
        name
    );


-- =====================================================
-- 2. REUSABLE COURSES
-- =====================================================

CREATE TABLE public.courses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    category_id UUID NOT NULL
        REFERENCES public.course_categories(id)
        ON DELETE RESTRICT,

    title TEXT NOT NULL,

    slug TEXT NOT NULL UNIQUE,

    short_description TEXT NOT NULL,

    description TEXT NOT NULL,

    learning_objectives TEXT[] NOT NULL
        DEFAULT ARRAY[]::TEXT[],

    curriculum JSONB NOT NULL
        DEFAULT '[]'::JSONB,

    prerequisites TEXT,

    difficulty_level TEXT NOT NULL
        DEFAULT 'beginner',

    default_duration_hours INTEGER,

    default_fee NUMERIC(14,2),

    currency TEXT NOT NULL DEFAULT 'NGN',

    status TEXT NOT NULL DEFAULT 'draft',

    published_at TIMESTAMPTZ,

    published_by UUID
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    created_by UUID NOT NULL
        REFERENCES public.staff_profiles(id)
        ON DELETE RESTRICT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT courses_title_valid
        CHECK (
            char_length(trim(title)) BETWEEN 3 AND 200
            AND title = trim(title)
        ),

    CONSTRAINT courses_slug_valid
        CHECK (
            char_length(slug) BETWEEN 3 AND 200
            AND slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'
        ),

    CONSTRAINT courses_short_description_valid
        CHECK (
            char_length(trim(short_description))
                BETWEEN 1 AND 500
        ),

    CONSTRAINT courses_description_valid
        CHECK (
            char_length(trim(description))
                BETWEEN 1 AND 20000
        ),

    CONSTRAINT courses_objectives_valid
        CHECK (
            cardinality(learning_objectives) <= 50
            AND array_position(
                learning_objectives,
                NULL
            ) IS NULL
        ),

    CONSTRAINT courses_curriculum_valid
        CHECK (
            jsonb_typeof(curriculum) = 'array'
        ),

    CONSTRAINT courses_prerequisites_valid
        CHECK (
            prerequisites IS NULL
            OR char_length(prerequisites) <= 5000
        ),

    CONSTRAINT courses_difficulty_valid
        CHECK (
            difficulty_level IN (
                'beginner',
                'intermediate',
                'advanced',
                'all_levels'
            )
        ),

    CONSTRAINT courses_duration_valid
        CHECK (
            default_duration_hours IS NULL
            OR default_duration_hours > 0
        ),

    CONSTRAINT courses_default_fee_valid
        CHECK (
            default_fee IS NULL
            OR (
                default_fee >= 0
                AND default_fee < 'NaN'::NUMERIC
            )
        ),

    CONSTRAINT courses_currency_valid
        CHECK (currency = 'NGN'),

    CONSTRAINT courses_status_valid
        CHECK (
            status IN (
                'draft',
                'published',
                'archived'
            )
        ),

    CONSTRAINT courses_publication_metadata_valid
        CHECK (
            (
                published_at IS NULL
                AND published_by IS NULL
            )
            OR (
                published_at IS NOT NULL
                AND published_by IS NOT NULL
            )
        ),

    CONSTRAINT courses_published_status_valid
        CHECK (
            status <> 'published'
            OR (
                published_at IS NOT NULL
                AND published_by IS NOT NULL
            )
        )
);


-- =====================================================
-- 3. COURSE INDEXES
-- =====================================================

CREATE INDEX courses_category_id_idx
    ON public.courses(category_id);

CREATE INDEX courses_status_idx
    ON public.courses(status);

CREATE INDEX courses_category_status_idx
    ON public.courses(category_id, status);

CREATE INDEX courses_created_by_idx
    ON public.courses(created_by);

CREATE INDEX courses_published_by_idx
    ON public.courses(published_by);


-- =====================================================
-- 4. REUSE EXISTING TIMESTAMP FUNCTION
-- =====================================================

CREATE TRIGGER course_categories_updated_at
    BEFORE UPDATE ON public.course_categories
    FOR EACH ROW
    EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER courses_updated_at
    BEFORE UPDATE ON public.courses
    FOR EACH ROW
    EXECUTE FUNCTION public.set_updated_at();


-- =====================================================
-- 5. SECURITY FOUNDATION
-- =====================================================

ALTER TABLE public.course_categories
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.courses
    ENABLE ROW LEVEL SECURITY;

REVOKE ALL PRIVILEGES
    ON TABLE public.course_categories, public.courses
    FROM PUBLIC, anon, authenticated,
         service_role, bynatek_enquiry_gateway;


-- =====================================================
-- 6. DATABASE DOCUMENTATION
-- =====================================================

COMMENT ON TABLE public.course_categories IS
    'Bynatek Academy course classification catalogue.';

COMMENT ON TABLE public.courses IS
    'Reusable Academy course definitions independent of individual training cohorts.';

COMMENT ON COLUMN public.courses.default_fee IS
    'Optional reference fee in NGN. Actual cohort pricing is configured separately.';

COMMENT ON COLUMN public.courses.curriculum IS
    'Structured curriculum represented as a JSON array.';

COMMIT;
