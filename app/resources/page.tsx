
import type { Metadata } from "next";
import Link from "next/link";
import PageHeader from "@/components/ui/PageHeader";

import {
  ChartNoAxesCombined,
  BrainCircuit,
  Laptop,
  GraduationCap,
  Megaphone,
  BookOpen,
  ArrowRight,
} from "lucide-react";

export const metadata: Metadata = {
  title: "Resources",
  description:
    "Explore educational articles, technology tutorials, data analytics insights, career guidance and updates from Bynatek Digital Limited.",
};

const categories = [
  {
    title: "Data & Analytics",
    slug: "data-analytics",
    icon: ChartNoAxesCombined,
    description:
      "Insights, tutorials and practical guides on data analytics, business intelligence and data science.",
  },
  {
    title: "Artificial Intelligence",
    slug: "artificial-intelligence",
    icon: BrainCircuit,
    description:
      "Explore artificial intelligence, machine learning, emerging tools and practical applications.",
  },
  {
    title: "Technology Tutorials",
    slug: "technology-tutorials",
    icon: Laptop,
    description:
      "Practical technology guides, software tutorials and solutions to common technical challenges.",
  },
  {
    title: "Career & Digital Skills",
    slug: "career-digital-skills",
    icon: GraduationCap,
    description:
      "Develop your professional capabilities through career guidance, learning resources and digital skills.",
  },
  {
    title: "Bynatek Updates",
    slug: "bynatek-updates",
    icon: Megaphone,
    description:
      "Stay informed about Bynatek's training programmes, announcements, events and activities.",
  },
];

export default function ResourcesPage() {
  return (
    <main>
      <PageHeader
        title="Resources"
        description="Explore technology insights, practical tutorials, educational resources and the latest updates from Bynatek."
      />

      {/* Resource categories */}
      <section className="bg-white py-16">
        <div className="mx-auto max-w-7xl px-6 lg:px-8">

          <div className="mb-10">
            <span className="text-sm font-bold uppercase tracking-widest text-secondary">
              Explore and Learn
            </span>

            <h2 className="mt-4 text-3xl font-bold text-primary sm:text-4xl">
              Browse by Category
            </h2>

            <p className="mt-4 max-w-2xl leading-relaxed text-muted">
              Discover resources across different areas
              of technology, professional development
              and digital learning.
            </p>
          </div>

          <div className="grid gap-5 sm:grid-cols-2 lg:grid-cols-3">

            {categories.map((category) => {
              const Icon = category.icon;

              return (
                <article
                  key={category.slug}
                  className="flex flex-col rounded-xl border border-border bg-white p-6 transition-shadow hover:shadow-md"
                >
                  <div className="mb-5 w-fit rounded-xl bg-primary/10 p-4">
                    <Icon
                      size={30}
                      className="text-primary"
                    />
                  </div>

                  <h3 className="text-xl font-bold text-primary">
                    {category.title}
                  </h3>

                  <p className="mt-3 flex-1 text-sm leading-relaxed text-muted">
                    {category.description}
                  </p>

                  <Link
                    href={`/resources/category/${category.slug}`}
                    className="mt-6 inline-flex items-center gap-2 text-sm font-semibold text-secondary hover:text-primary"
                  >
                    Explore Category
                    <ArrowRight size={16} />
                  </Link>
                </article>
              );
            })}

          </div>
        </div>
      </section>

      {/* Latest articles */}
      <section
        id="articles"
        className="scroll-mt-40 bg-background py-20"
      >
        <div className="mx-auto max-w-7xl px-6 lg:px-8">

          <div className="mb-10">
            <span className="text-sm font-bold uppercase tracking-widest text-secondary">
              Knowledge Hub
            </span>

            <h2 className="mt-4 text-3xl font-bold text-primary sm:text-4xl">
              Latest Articles
            </h2>

            <p className="mt-4 text-muted">
              Discover our latest educational content,
              technology insights and company updates.
            </p>
          </div>

          {/* Temporary empty state */}
          <div className="rounded-2xl border border-dashed border-slate-300 bg-white px-6 py-16 text-center">

            <BookOpen
              size={48}
              className="mx-auto text-secondary"
            />

            <h3 className="mt-5 text-xl font-bold text-primary">
              No Articles Published Yet
            </h3>

            <p className="mx-auto mt-4 max-w-lg leading-relaxed text-muted">
              Our resource library is currently being
              prepared. Educational articles, practical
              tutorials and technology updates will
              appear here as they are published.
            </p>

          </div>
        </div>
      </section>

      {/* Academy CTA */}
      <section className="bg-primary px-6 py-16 text-center text-white">

        <h2 className="text-3xl font-bold">
          Ready to Take Your Learning Further?
        </h2>

        <p className="mx-auto mt-4 max-w-2xl leading-relaxed text-slate-200">
          Develop practical technology skills through
          structured training programmes at Bynatek Academy.
        </p>

        <Link
          href="/academy"
          className="mt-8 inline-flex items-center gap-2 rounded-lg bg-white px-6 py-3 font-semibold text-primary hover:bg-slate-100"
        >
          Explore Bynatek Academy
          <ArrowRight size={18} />
        </Link>

      </section>
    </main>
  );
}
