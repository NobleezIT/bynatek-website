
import type { ReactNode } from "react";
import Image from "next/image";
import Link from "next/link";
import { ChevronRight } from "lucide-react";

type PageHeaderProps = {
  title: string;
  description: string;
  children?: ReactNode;
  image?: { src: string; alt: string };
};

export default function PageHeader({
  title,
  description,
  children,
  image,
}: PageHeaderProps) {
  return (
    <section className="relative isolate overflow-hidden bg-gradient-to-br from-navy via-primary to-[#24537f] text-white">

      <div
        aria-hidden="true"
        className="absolute -right-24 -top-24 h-80 w-80 rounded-full bg-secondary/20 blur-3xl"
      />

      <div className="content-shell relative py-10 sm:py-14 lg:py-16">

        <div className={image ? "grid items-center gap-7 lg:grid-cols-[1fr_20rem] lg:gap-12" : undefined}>
          <div>
            <nav
              aria-label="Breadcrumb"
              className="mb-6 flex items-center gap-2 text-sm text-slate-300"
            >
              <Link href="/" className="hover:text-white">
                Home
              </Link>

              <ChevronRight aria-hidden="true" size={16} />

              <span aria-current="page" className="text-white">
                {title}
              </span>
            </nav>

            <h1 className="text-[clamp(2.25rem,5vw,4.25rem)] font-bold leading-tight tracking-[-0.035em]">
              {title}
            </h1>

            <p className="mt-5 max-w-3xl text-base leading-relaxed text-slate-200 sm:text-lg">
              {description}
            </p>
            {children}
          </div>
          {image && (
            <div className="relative aspect-[16/9] overflow-hidden rounded-2xl bg-sky-100/10 shadow-md">
              <Image src={image.src} alt={image.alt} fill sizes="(min-width: 1024px) 320px, 100vw" className="object-cover" />
            </div>
          )}
        </div>

      </div>
    </section>
  );
}
