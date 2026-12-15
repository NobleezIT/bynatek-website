import Image from "next/image";
import { getResourceCover } from "@/lib/resources/covers";
import Link from "next/link";
import { notFound } from "next/navigation";
import { requirePermission } from "@/lib/auth/server";
import { resourceCategories, type ResourcePost } from "@/lib/resources/catalogue";
import { createClient } from "@/lib/supabase/server";
import ResourceEditor from "./editor";

export default async function AdminResources({ searchParams }: { searchParams: Promise<{ edit?: string }> }) {
  await requirePermission("content.manage");
  const { edit } = await searchParams;
  const client = await createClient();
  const { data: posts, error } = await client.from("resource_posts").select("slug,title,category,published_at")
    .order("published_at", { ascending: false, nullsFirst: true }).order("title")
    .returns<Pick<ResourcePost, "slug" | "title" | "category" | "published_at">[]>();
  if (error) throw new Error("Could not load resources");
  let post: ResourcePost | undefined;
  if (typeof edit === "string" && edit) {
    const result = await client.from("resource_posts").select("*").eq("slug", edit).maybeSingle<ResourcePost>();
    if (result.error) throw new Error("Could not load resource");
    if (!result.data) notFound();
    post = result.data;
  }
  const cover = post && getResourceCover(post.slug);
  return <section className="mx-auto max-w-5xl space-y-6">
    <h1 className="text-3xl font-bold text-primary">Resources</h1>
    <div className="grid gap-6 lg:grid-cols-[1fr_2fr]">
      <aside>
        <Link href="/admin/resources" className="font-semibold text-primary underline">New resource</Link>
        <ul className="mt-4 space-y-3">
          {posts.map((item) => <li key={item.slug} className="rounded-lg border border-border p-3">
            <Link href={"/admin/resources?edit=" + item.slug} className="font-semibold text-primary hover:underline">{item.title}</Link>
            <p className="text-sm text-muted">{resourceCategories[item.category]} · {item.published_at ? "Published" : "Draft"}</p>
          </li>)}
        </ul>
      </aside>
      <div>
        <h2 className="mb-3 text-xl font-bold">{post ? "Edit resource" : "New resource"}</h2>
        {post?.published_at && <Link className="mb-3 inline-block text-primary underline" href={"/resources/" + post.slug}>View published resource</Link>}
        {cover && <Image src={cover.image} alt={cover.alt} className="mb-4 h-auto w-full rounded-xl" sizes="(max-width: 1024px) 100vw, 640px" />}
        <ResourceEditor key={post?.slug ?? "new"} post={post} />
      </div>
    </div>
  </section>;
}
