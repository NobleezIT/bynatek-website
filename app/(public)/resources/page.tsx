import Image from "next/image";
import { getResourceCover } from "@/lib/resources/covers";
import type { Metadata } from "next";
import Link from "next/link";
import PageHeader from "@/components/ui/PageHeader";
import { isResourceCategory, resourceCategories, resourceDate, type ResourcePost } from "@/lib/resources/catalogue";
import { publicResources } from "@/lib/resources/public";

export const metadata: Metadata = {
  title: "Resources",
  description: "Explore tech news, articles, vacancies, scholarships and other opportunities in Nigeria and beyond.",
};

export default async function ResourcesPage({ searchParams }: { searchParams: Promise<{ category?: string }> }) {
  const { category } = await searchParams;
  const selected = typeof category === "string" && isResourceCategory(category) ? category : null;
  const query = (await publicResources()).select("slug,title,summary,category,scope,deadline,published_at")
    .order("scope", { ascending: false }).order("published_at", { ascending: false }).order("slug");
  const { data, error } = await (selected ? query.eq("category", selected) : query)
    .returns<Pick<ResourcePost, "slug" | "title" | "summary" | "category" | "scope" | "deadline" | "published_at">[]>();

  return (
    <main>
      <PageHeader title="Resources" description="Tech news, practical articles, jobs, scholarships and opportunities in Nigeria and beyond." />
      <section className="mx-auto max-w-7xl px-6 py-12 lg:px-8">
        <nav aria-label="Resource categories" className="mb-8 flex flex-wrap gap-2">
          {[["", "All resources"], ...Object.entries(resourceCategories)].map(([key, label]) => (
            <Link key={key} href={key ? "/resources?category=" + key : "/resources"}
              aria-current={key === (selected ?? "") ? "page" : undefined}
              className={"rounded-full border px-4 py-2 text-sm font-semibold " + (key === (selected ?? "") ? "bg-primary text-white" : "border-border text-primary hover:bg-sky-50")}>
              {label}
            </Link>
          ))}
        </nav>
        {error ? <p role="status">Resources are temporarily unavailable. Please try again later.</p>
          : !data?.length ? <p>No resources have been published here yet.</p>
          : <div className="grid gap-5 sm:grid-cols-2 lg:grid-cols-3">
              {data.map((post) => { const cover = getResourceCover(post.slug); return <article key={post.slug} className="rounded-xl border border-border bg-white p-6 shadow-sm">
                {cover && <Image src={cover.image} alt={cover.alt} className="mb-4 aspect-video w-full rounded-lg object-cover" sizes="(max-width: 640px) 100vw, (max-width: 1024px) 50vw, 33vw" />}
                <p className="text-sm font-semibold text-primary">{resourceCategories[post.category]} · {post.scope === "nigeria" ? "Nigeria" : "International"}</p>
                <h2 className="my-3 text-xl font-bold text-primary"><Link href={"/resources/" + post.slug} className="hover:underline">{post.title}</Link></h2>
                <p className="text-muted">{post.summary}</p>
                {post.deadline && <p className="mt-4 text-sm font-semibold">Deadline {resourceDate(post.deadline)}</p>}
              </article>; })}
            </div>}
      </section>
    </main>
  );
}
