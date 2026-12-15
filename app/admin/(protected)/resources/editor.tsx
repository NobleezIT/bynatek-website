"use client";

import { useActionState, useState } from "react";
import { resourceCategories, type ResourcePost } from "@/lib/resources/catalogue";
import { saveResource } from "./actions";

const fieldStyle = "mt-1 w-full rounded-lg border border-border bg-white px-3 py-2 text-slate-900";

export default function ResourceEditor({ post }: { post?: ResourcePost }) {
  const [message, action, pending] = useActionState(saveResource.bind(null, post?.slug ?? null, post?.published_at ?? null), "");
  const [fields, setFields] = useState({
    title: post?.title ?? "",
    slug: "",
    category: post?.category ?? "articles",
    scope: post?.scope ?? "nigeria",
    summary: post?.summary ?? "",
    body: post?.body ?? "",
    source: post?.source_url ?? "",
    deadline: post?.deadline ?? "",
  });
  function field(name: keyof typeof fields) {
    return {
      name,
      value: fields[name],
      onChange: (event: React.ChangeEvent<HTMLInputElement | HTMLTextAreaElement | HTMLSelectElement>) =>
        setFields((current) => ({ ...current, [name]: event.target.value })),
    };
  }
  return <form action={action} className="grid gap-4 rounded-xl border border-border bg-white p-5">
    <label>Title<input {...field("title")} required maxLength={160} className={fieldStyle} /></label>
    {!post && <label>Web address ending<input {...field("slug")} required maxLength={100} pattern="[a-z0-9]+(-[a-z0-9]+)*" placeholder="getting-started-with-excel" className={fieldStyle} /></label>}
    <div className="grid gap-4 sm:grid-cols-2">
      <label>Category<select {...field("category")} className={fieldStyle}>
        {Object.entries(resourceCategories).map(([key, label]) => <option key={key} value={key}>{label}</option>)}
      </select></label>
      <label>Location<select {...field("scope")} className={fieldStyle}>
        <option value="nigeria">Nigeria</option><option value="international">International</option>
      </select></label>
    </div>
    <label>Summary<textarea {...field("summary")} rows={2} required maxLength={320} className={fieldStyle} /></label>
    <label>Body<textarea {...field("body")} rows={9} required maxLength={30000} className={fieldStyle} /></label>
    <details className="rounded-lg border border-border p-3">
      <summary className="cursor-pointer font-semibold">Preview body</summary>
      <p className="mt-3 whitespace-pre-wrap break-words">{fields.body}</p>
    </details>
    <label>Official source URL <span className="text-sm text-muted">(optional for articles)</span><input type="url" {...field("source")} maxLength={2000} className={fieldStyle} /></label>
    <label>Deadline <span className="text-sm text-muted">(optional)</span><input type="date" {...field("deadline")} className={fieldStyle} /></label>
    {message && <p role="alert" className="text-red-800">{message}</p>}
    <div className="flex flex-wrap gap-3">
      <button name="intent" value="draft" disabled={pending} className="rounded-lg border border-border px-4 py-2 font-semibold disabled:opacity-50">{post?.published_at ? "Move to draft" : "Save draft"}</button>
      <button name="intent" value="publish" disabled={pending} className="rounded-lg bg-primary px-4 py-2 font-semibold text-white disabled:opacity-50">{post?.published_at ? "Update published post" : "Publish"}</button>
    </div>
  </form>;
}
