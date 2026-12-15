import Image from "next/image";
import ResourceBody from "@/components/resources/ResourceBody";
import { getResourceCover } from "@/lib/resources/covers";
import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { cache } from "react";
import { resourceCategories, resourceDate, safeSource, type ResourcePost } from "@/lib/resources/catalogue";
import { publicResources } from "@/lib/resources/public";

const getPost = cache(async (slug: string) => {
  const { data, error } = await (await publicResources()).select("*").eq("slug", slug).maybeSingle<ResourcePost>();
  if (error) throw new Error("Could not load resource");
  if (!data) notFound();
  return data;
});

type Props = { params: Promise<{ slug: string }> };

export async function generateMetadata({ params }: Props): Promise<Metadata> {
  const post = await getPost((await params).slug);
  return { title: post.title, description: post.summary, alternates: { canonical: "/resources/" + post.slug } };
}

export default async function ResourceDetail({ params }: Props) {
  const post = await getPost((await params).slug);
  const cover = getResourceCover(post.slug);
  const source = post.source_url && safeSource(post.source_url);
  return <main className="mx-auto max-w-3xl px-6 py-12">
    <Link className="font-semibold text-primary underline" href="/resources">All resources</Link>
    <article className="mt-8">
      <p className="text-sm font-semibold text-primary">{resourceCategories[post.category]} · {post.scope === "nigeria" ? "Nigeria" : "International"}</p>
      <h1 className="mt-3 text-4xl font-bold text-primary">{post.title}</h1>
      <p className="mt-4 text-lg text-muted">{post.summary}</p>
      {post.published_at && <p className="mt-4 text-sm text-muted">Published {resourceDate(post.published_at)}</p>}
      {post.deadline && <p className="mt-2 font-semibold">Deadline {resourceDate(post.deadline)}</p>}
      {cover && <Image src={cover.image} alt={cover.alt} className="mt-8 h-auto w-full rounded-xl" sizes="(max-width: 768px) 100vw, 720px" />}
      <div className="mt-8"><ResourceBody body={post.body} slug={post.slug} images={Object.fromEntries(Object.entries(post.body_images ?? {}).map(([id, image]) => [id, image.alt]))} /></div>
      {source && <a className="mt-8 inline-block font-semibold text-primary underline" href={source} rel="nofollow">Visit official source</a>}
    </article>
  </main>;
}
