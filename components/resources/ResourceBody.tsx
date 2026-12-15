import { splitResourceBody, type BodyImage } from "@/lib/resources/body-images";

export default function ResourceBody({ body, slug, images, localImages = {} }: {
  body: string;
  slug: string;
  images: Record<string, string>;
  localImages?: Record<string, BodyImage>;
}) {
  return <div className="space-y-4 break-words leading-relaxed">
    {splitResourceBody(body).map(({ text, imageId }, index) => {
      if (!imageId) return text.trim() && <div key={index} className="whitespace-pre-wrap">{text.trim()}</div>;
      const local = localImages[imageId];
      const alt = local?.alt ?? images[imageId];
      if (!alt) return null;
      const src = local ? "data:image/jpeg;base64," + local.data : "/api/resources/images/" + slug + "/" + imageId;
      // The same element supports a local preview and the access-controlled image route.
      // eslint-disable-next-line @next/next/no-img-element
      return <img key={index} src={src} alt={alt} loading="lazy" className="mx-auto max-h-[36rem] max-w-full rounded-xl object-contain" />;
    })}
  </div>;
}
