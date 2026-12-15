import { createClient } from "@/lib/supabase/server";
import type { BodyImage } from "@/lib/resources/body-images";

export async function GET(_request: Request, { params }: { params: Promise<{ slug: string; id: string }> }) {
  const { slug, id } = await params;
  if (!/^[a-f0-9-]{36}$/.test(id)) return new Response(null, { status: 404 });
  const client = await createClient();
  const { data, error } = await client.from("resource_posts")
    .select("image:body_images->" + id).eq("slug", slug).maybeSingle<{ image: BodyImage | null }>();
  if (error) return new Response(null, { status: 503 });
  if (!data?.image) return new Response(null, { status: 404 });
  return new Response(Uint8Array.from(Buffer.from(data.image.data, "base64")), {
    headers: {
      "Content-Type": "image/jpeg",
      "Cache-Control": "private, no-store",
      "X-Content-Type-Options": "nosniff",
    },
  });
}
