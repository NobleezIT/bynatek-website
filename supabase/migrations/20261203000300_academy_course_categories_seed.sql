
BEGIN;

-- =====================================================
-- BYNATEK DIGITAL LIMITED
-- STEP 21.4.1 - INITIAL ACADEMY CATEGORIES
-- =====================================================

INSERT INTO public.course_categories (
    name,
    slug,
    description,
    display_order,
    is_active
)
VALUES
(
    'Data Analytics & Business Intelligence',
    'data-analytics-business-intelligence',
    'Professional training in data analysis, business intelligence, reporting, visualisation and data-driven decision-making.',
    1,
    true
),
(
    'Data Science & Machine Learning',
    'data-science-machine-learning',
    'Training in Python, statistics, data science, predictive modelling and machine learning.',
    2,
    true
),
(
    'Artificial Intelligence & Automation',
    'artificial-intelligence-automation',
    'Practical and technical training in artificial intelligence, generative AI, prompt engineering, intelligent workflows and automation.',
    3,
    true
),
(
    'Information Technology & Applications',
    'information-technology-applications',
    'Professional training in computer applications, workplace technology, digital productivity and information technology fundamentals.',
    4,
    true
),
(
    'Cybersecurity',
    'cybersecurity',
    'Training in information security, cybersecurity fundamentals, network security and responsible security practices.',
    5,
    true
),
(
    'Cloud Computing',
    'cloud-computing',
    'Training in cloud computing fundamentals, cloud platforms, infrastructure and cloud-based technology solutions.',
    6,
    true
);

COMMIT;
