"use client";

import { useActionState, useRef, useState } from "react";
import ResourceBody from "@/components/resources/ResourceBody";
import { maxBodyImages, splitResourceBody, type BodyImage } from "@/lib/resources/body-images";
import { prepareBodyImage } from "@/lib/resources/prepare-image";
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
  const textarea = useRef<HTMLTextAreaElement>(null);
  const [images, setImages] = useState(post?.body_images ?? {});
  const [file, setFile] = useState<File>();
  const [alt, setAlt] = useState("");
  const [imageMessage, setImageMessage] = useState("");
  const [preparing, setPreparing] = useState(false);
  const [imageInputKey, setImageInputKey] = useState(0);
  const referencedImages = Object.fromEntries(splitResourceBody(fields.body).flatMap(({ imageId }) =>
    imageId && images[imageId] ? [[imageId, images[imageId]]] : []
  ));

  async function insertImage() {
    if (!file || !alt.trim()) {
      setImageMessage("Choose an image and enter a short description.");
      return;
    }
    if (Object.keys(referencedImages).length >= maxBodyImages) {
      setImageMessage("Use up to eight images in the body.");
      return;
    }
    const position = textarea.current?.selectionStart ?? fields.body.length;
    setPreparing(true);
    try {
      const data = await prepareBodyImage(file);
      const id = crypto.randomUUID();
      setImages((current) => ({ ...current, [id]: { data, alt: alt.trim() } satisfies BodyImage }));
      const marker = "\n\n[[image:" + id + "]]\n\n";
      setFields((current) => ({ ...current, body: current.body.slice(0, position) + marker + current.body.slice(position) }));
      setFile(undefined);
      setAlt("");
      setImageInputKey((key) => key + 1);
      setImageMessage("Image inserted. Open Preview body to see it.");
      requestAnimationFrame(() => {
        textarea.current?.focus();
        textarea.current?.setSelectionRange(position + marker.length, position + marker.length);
      });
    } catch (error) {
      setImageMessage(error instanceof Error ? error.message : "Could not prepare the image.");
    } finally {
      setPreparing(false);
    }
  }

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
    <label>Body<textarea ref={textarea} {...field("body")} rows={9} required maxLength={30000} disabled={preparing} className={fieldStyle} /></label>
    <input type="hidden" name="bodyImages" value={JSON.stringify(referencedImages)} />
    <fieldset className="grid gap-3 rounded-lg border border-border p-3" disabled={preparing || pending}>
      <legend className="font-semibold">Insert image</legend>
      <p className="text-sm text-muted">Place the cursor where the image should appear. You can move or remove the image by moving or deleting its marker in the body.</p>
      <label>Image file<input key={imageInputKey} type="file" accept="image/jpeg,image/png,image/webp" onChange={(event) => setFile(event.target.files?.[0])} className={fieldStyle} /></label>
      <label>Image description (alt text)<input value={alt} maxLength={240} onChange={(event) => setAlt(event.target.value)} className={fieldStyle} /></label>
      <button type="button" onClick={insertImage} className="w-fit rounded-lg border border-border px-3 py-2 font-semibold">Insert at cursor</button>
    </fieldset>
    {imageMessage && <p role="status">{imageMessage}</p>}
    <details className="rounded-lg border border-border p-3">
      <summary className="cursor-pointer font-semibold">Preview body</summary>
      <div className="mt-3"><ResourceBody body={fields.body} slug={post?.slug ?? fields.slug} images={{}} localImages={images} /></div>
    </details>
    <label>Official source URL <span className="text-sm text-muted">(optional for articles)</span><input type="url" {...field("source")} maxLength={2000} className={fieldStyle} /></label>
    <label>Deadline <span className="text-sm text-muted">(optional)</span><input type="date" {...field("deadline")} className={fieldStyle} /></label>
    {message && <p role="alert" className="text-red-800">{message}</p>}
    <div className="flex flex-wrap gap-3">
      <button name="intent" value="draft" disabled={pending || preparing} className="rounded-lg border border-border px-4 py-2 font-semibold disabled:opacity-50">{post?.published_at ? "Move to draft" : "Save draft"}</button>
      <button name="intent" value="publish" disabled={pending || preparing} className="rounded-lg bg-primary px-4 py-2 font-semibold text-white disabled:opacity-50">{post?.published_at ? "Update published post" : "Publish"}</button>
    </div>
  </form>;
}
