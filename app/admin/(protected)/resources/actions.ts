"use server";

import { redirect } from "next/navigation";
import { revalidatePath } from "next/cache";
import { requirePermission } from "@/lib/auth/server";
import { createClient } from "@/lib/supabase/server";
import { maxBodyImages, maxImageBytes, splitResourceBody, type BodyImage } from "@/lib/resources/body-images";
import { isResourceCategory, safeSource } from "@/lib/resources/catalogue";

export async function saveResource(existingSlug: string | null, publishedAt: string | null, _message: string, form: FormData): Promise<string> {
  await requirePermission("content.manage");
  const value = (key: string) => String(form.get(key) ?? "").trim();
  const title = value("title");
  const summary = value("summary");
  const body = value("body");
  const category = value("category");
  const scope = value("scope");
  const deadline = value("deadline");
  const source = value("source");
  const sourceUrl = source ? safeSource(source) : null;
  const slug = existingSlug ?? value("slug");
  const intent = value("intent");
  if (!/^[a-z0-9]+(-[a-z0-9]+)*$/.test(slug) || slug.length > 100) {
    return "Use a web address ending with lowercase letters, numbers and single hyphens.";
  }
  if (!title || title.length > 160 || !summary || summary.length > 320 || !body || body.length > 30000) {
    return "Enter a title, summary and body within the character limits.";
  }
  if (!isResourceCategory(category) || !["nigeria", "international"].includes(scope)) return "Select a category and location.";
  if ((!sourceUrl && (source || category !== "articles")) || (sourceUrl && sourceUrl.length > 2000)) {
    return "Enter a valid http or https link to the original source.";
  }
  if (deadline && !/^\d{4}-\d{2}-\d{2}$/.test(deadline)) return "Enter a valid deadline.";
  if (intent !== "publish" && intent !== "draft") return "Choose how to save the resource.";
  const imageIds = [...new Set(splitResourceBody(body).flatMap(({ imageId }) => imageId ? [imageId] : []))];
  if (imageIds.length > maxBodyImages) return "Use up to eight images in the body.";
  let images: Record<string, BodyImage> = {};
  try {
    const submitted = JSON.parse(value("bodyImages") || "{}") as Record<string, BodyImage>;
    images = Object.fromEntries(imageIds.map((id) => {
      const image = submitted[id];
      if (typeof image?.data !== "string" || image.data.length > maxImageBytes * 4 / 3 ||
          !/^\/9j\/[A-Za-z0-9+/]+={0,2}$/.test(image.data) ||
          typeof image.alt !== "string" || !image.alt.trim() || image.alt.length > 240) {
        throw new Error("Invalid image");
      }
      const bytes = Buffer.from(image.data, "base64");
      if (bytes.at(-2) !== 255 || bytes.at(-1) !== 217) throw new Error("Invalid JPEG");
      return [id, { data: image.data, alt: image.alt.trim() }];
    }));
  } catch {
    return "An image is missing or invalid. Remove its marker and insert the image again.";
  }
  const row = {
    body_images: images,
    title, summary, body, category, scope,
    source_url: sourceUrl,
    deadline: deadline || null,
    published_at: intent === "publish" ? publishedAt ?? new Date().toISOString() : null,
  };
  const table = (await createClient()).from("resource_posts");
  const mutation = existingSlug ? table.update(row).eq("slug", existingSlug) : table.insert({ ...row, slug });
  const { data, error } = await mutation.select("slug").single();
  if (error?.code === "23505") return "That web address ending is already in use.";
  if (error || !data) return "The resource could not be saved. Check the details and try again.";
  revalidatePath("/resources");
  revalidatePath("/resources/" + slug);
  revalidatePath("/sitemap.xml");
  redirect("/admin/resources?edit=" + slug);
}
