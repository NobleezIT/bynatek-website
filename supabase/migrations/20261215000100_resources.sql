BEGIN;
CREATE TABLE public.resource_posts (
  slug text PRIMARY KEY CHECK (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$' AND length(slug) <= 100),
  title text NOT NULL CHECK (length(btrim(title)) BETWEEN 1 AND 160),
  summary text NOT NULL CHECK (length(btrim(summary)) BETWEEN 1 AND 320),
  body text NOT NULL CHECK (length(btrim(body)) BETWEEN 1 AND 30000),
  category text NOT NULL CHECK (category IN ('articles', 'tech-news', 'jobs', 'scholarships', 'opportunities')),
  scope text NOT NULL CHECK (scope IN ('nigeria', 'international')),
  source_url text CHECK (source_url ~* '^https?://[^[:space:]]+$' AND length(source_url) <= 2000),
  deadline date,
  published_at timestamptz,
  CHECK (category = 'articles' OR source_url IS NOT NULL)
);

ALTER TABLE public.resource_posts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.resource_posts FROM anon, authenticated;
GRANT SELECT ON public.resource_posts TO anon, authenticated;
GRANT INSERT, UPDATE ON public.resource_posts TO authenticated;

CREATE POLICY "Public can read published resources" ON public.resource_posts
  FOR SELECT TO anon, authenticated USING (published_at <= now());
CREATE POLICY "Content staff can read drafts" ON public.resource_posts
  FOR SELECT TO authenticated USING ((SELECT private.is_super_admin()) OR (SELECT private.has_role('content_manager')));
CREATE POLICY "Content staff can insert resources" ON public.resource_posts
  FOR INSERT TO authenticated WITH CHECK ((SELECT private.is_super_admin()) OR (SELECT private.has_role('content_manager')));
CREATE POLICY "Content staff can update resources" ON public.resource_posts
  FOR UPDATE TO authenticated
  USING ((SELECT private.is_super_admin()) OR (SELECT private.has_role('content_manager')))
  WITH CHECK ((SELECT private.is_super_admin()) OR (SELECT private.has_role('content_manager')));
COMMIT;
