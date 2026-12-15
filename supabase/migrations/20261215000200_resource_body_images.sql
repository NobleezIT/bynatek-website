ALTER TABLE public.resource_posts
ADD COLUMN body_images jsonb NOT NULL DEFAULT '{}'::jsonb
CHECK (jsonb_typeof(body_images) = 'object' AND octet_length(body_images::text) <= 850000);
NOTIFY pgrst, 'reload schema';
