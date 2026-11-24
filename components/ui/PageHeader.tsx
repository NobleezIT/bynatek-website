
import Link from "next/link";
import { ChevronRight } from "lucide-react";

type PageHeaderProps = {
  title: string;
  description: string;
};

export default function PageHeader({
  title,
  description,
}: PageHeaderProps) {
  return (
    <section className="relative overflow-hidden bg-primary text-white">

      <div
        aria-hidden="true"
        className="absolute -right-24 -top-24 h-80 w-80 rounded-full bg-secondary/20 blur-3xl"
      />

      <div className="relative mx-auto max-w-7xl px-6 py-14 lg:px-8 lg:py-20">

        <nav
          aria-label="Breadcrumb"
          className="mb-6 flex items-center gap-2 text-sm text-slate-300"
        >
          <Link href="/" className="hover:text-white">
            Home
          </Link>

          <ChevronRight size={16} />

          <span aria-current="page" className="text-white">
            {title}
          </span>
        </nav>

        <h1 className="text-4xl font-bold tracking-tight sm:text-5xl">
          {title}
        </h1>

        <p className="mt-5 max-w-3xl text-base leading-relaxed text-slate-200 sm:text-lg">
          {description}
        </p>

      </div>
    </section>
  );
}
