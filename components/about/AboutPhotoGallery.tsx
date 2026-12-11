"use client";

import Image from "next/image";
import { ChevronLeft, ChevronRight } from "lucide-react";
import { useRef, useState } from "react";

const photos = [
  {
    src: "/images/about/hands-on-session.webp",
    alt: "Participants gather around a computer during a hands-on session.",
    caption: "Hands-on session",
  },
  {
    src: "/images/about/at-the-desk.webp",
    alt: "A presenter sits behind two laptops at a desk.",
    caption: "At the desk",
  },
  {
    src: "/images/about/classroom.webp",
    alt: "Participants sit with laptops and desktop computers in a training room.",
    caption: "Classroom wide shot",
  },
];

export default function AboutPhotoGallery() {
  const track = useRef<HTMLDivElement>(null);
  const [active, setActive] = useState(0);

  function showPhoto(index: number) {
    const element = track.current;
    if (!element) return;
    const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    element.scrollTo({
      left: index * element.clientWidth,
      behavior: reducedMotion ? "instant" : "smooth",
    });
  }

  return (
    <section className="min-w-0" aria-labelledby="about-photos">
      <div className="mb-3 flex flex-wrap items-center justify-between gap-3">
        <h2 id="about-photos" className="text-xl font-bold text-primary">Bynatek in action</h2>
        <div className="flex items-center gap-2">
          <button
            type="button"
            aria-label="Previous photo"
            aria-controls="about-photo-track"
            disabled={active === 0}
            onClick={() => showPhoto(active - 1)}
            className="brand-action brand-action-secondary !px-3 disabled:opacity-40"
          >
            <ChevronLeft size={18} aria-hidden="true" />
          </button>
          <p aria-live="polite" className="min-w-[3rem] text-center text-sm tabular-nums text-primary">
            {active + 1} / {photos.length}
          </p>
          <button
            type="button"
            aria-label="Next photo"
            aria-controls="about-photo-track"
            disabled={active === photos.length - 1}
            onClick={() => showPhoto(active + 1)}
            className="brand-action brand-action-secondary !px-3 disabled:opacity-40"
          >
            <ChevronRight size={18} aria-hidden="true" />
          </button>
        </div>
      </div>
      <div
        ref={track}
        id="about-photo-track"
        role="region"
        aria-label="About Bynatek photos"
        tabIndex={0}
        className="flex snap-x snap-mandatory overflow-x-auto rounded-2xl border border-border bg-background focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-secondary [scrollbar-width:none]"
        onScroll={(event) => {
          const { scrollLeft, clientWidth } = event.currentTarget;
          if (clientWidth > 0) {
            setActive(Math.min(photos.length - 1, Math.max(0, Math.round(scrollLeft / clientWidth))));
          }
        }}
      >
        {photos.map(({ src, alt, caption }) => (
          <figure key={src} className="w-full shrink-0 snap-start">
            <div className="relative aspect-[4/3] bg-slate-100">
              <Image src={src} alt={alt} fill sizes="(min-width: 1024px) 560px, 100vw" className="object-contain" />
            </div>
            <figcaption className="bg-white px-4 py-3 text-sm font-semibold text-primary">{caption}</figcaption>
          </figure>
        ))}
      </div>
    </section>
  );
}
