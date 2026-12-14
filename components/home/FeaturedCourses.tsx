import Link from "next/link";
import { ArrowUpRight } from "lucide-react";
import { featuredAcademyCourses } from "@/lib/academy/featured-courses";

export default function FeaturedCourses() {
  return (
    <section id="courses" className="scroll-mt-36 bg-sky-50 py-12 sm:py-16" aria-labelledby="featured-courses">
      <div className="content-shell">
        <h2 id="featured-courses" className="section-heading">Courses open for applications</h2>
        <p className="mt-3 max-w-2xl text-foreground">
          Apply online now. We’ll confirm intake dates and payment details with you separately.
        </p>
        <div className="mt-8 grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
          {featuredAcademyCourses.map((course) => (
            <article key={course.applicationSlug} className="brand-card interactive-card flex flex-col border-t-4 border-t-accent">
              <p className="mb-2 text-sm font-semibold text-primary">{course.duration}</p>
              <h3 className="text-xl font-bold leading-snug text-primary">{course.title}</h3>
              <dl className="my-5 flex-1 space-y-2 rounded-lg bg-slate-50 p-3 text-sm">
                {course.fees.map(({ format, amount }) => (
                  <div key={format} className="flex justify-between gap-3">
                    <dt>{format}</dt>
                    <dd className="shrink-0 font-semibold text-primary">{amount}</dd>
                  </div>
                ))}
              </dl>
              <Link
                href={`/academy/apply/${course.applicationSlug}`}
                aria-label={`View course details for ${course.title}`}
                className="brand-action brand-action-secondary self-start"
              >
                View course details <ArrowUpRight aria-hidden="true" size={17} />
              </Link>
            </article>
          ))}
        </div>
        <Link href="/academy" className="mt-6 inline-flex min-h-11 items-center font-semibold text-primary underline underline-offset-4">
          View the full Academy catalogue
        </Link>
      </div>
    </section>
  );
}
