import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { ArrowDown, Check } from "lucide-react";
import ContactForm from "@/components/contact/ContactForm";
import PageHeader from "@/components/ui/PageHeader";
import { featuredAcademyCourses } from "@/lib/academy/featured-courses";
import { getPreIntakeCourse } from "@/lib/academy/pre-intake";

export const metadata: Metadata = { title: "Apply to Bynatek Academy" };

export default async function Page({ params }: { params: Promise<{ course: string }> }) {
  const { course } = await params;
  const application = getPreIntakeCourse(course);
  const details = featuredAcademyCourses.find(({ applicationSlug }) => applicationSlug === course);
  if (!application || !details) notFound();

  return (
    <main>
      <PageHeader title={application.title} description={details.description}>
        <div className="mt-6 flex flex-wrap items-center gap-4">
          <a href="#application" className="brand-action brand-action-secondary">
            Apply <ArrowDown aria-hidden="true" size={17} />
          </a>
          <p className="font-semibold text-sky-100">{details.duration}</p>
        </div>
      </PageHeader>

      <div className="content-shell grid gap-7 py-10 sm:py-14 lg:grid-cols-[minmax(0,1fr)_minmax(0,24rem)] lg:gap-12">
        <section aria-labelledby="outcomes">
          <h2 id="outcomes" className="section-heading">What you’ll learn</h2>
          <ul className="mt-5 space-y-4">
            {details.outcomes.map((outcome) => (
              <li key={outcome} className="flex items-start gap-3 leading-relaxed">
                <Check aria-hidden="true" size={20} className="mt-1 shrink-0 text-primary" />
                {outcome}
              </li>
            ))}
          </ul>
          <h2 className="mt-8 text-xl font-bold text-primary">Who it’s for</h2>
          <p className="mt-2 leading-relaxed">{details.audience}</p>
        </section>

        <section className="brand-card self-start" aria-labelledby="fees">
          <h2 id="fees" className="text-xl font-bold text-primary">Formats and fees</h2>
          <dl className="mt-3 divide-y divide-border">
            {details.fees.map(({ format, amount }) => (
              <div key={format} className="flex flex-wrap justify-between gap-x-4 gap-y-1 py-3">
                <dt>{format}</dt>
                <dd className="font-bold text-primary">{amount}</dd>
              </div>
            ))}
          </dl>
          <p className="mt-3 text-sm leading-relaxed text-foreground">
            We’ll contact you on WhatsApp to confirm intake dates and payment details. No payment is due when you apply.
          </p>
        </section>
      </div>

      <section id="application" className="scroll-mt-36 border-t border-border bg-sky-50 py-10 sm:py-14" aria-label="Course application">
        <div className="mx-auto max-w-2xl px-5 sm:px-7">
          <ContactForm application={application} />
          <Link href="/academy" className="mt-6 inline-flex min-h-11 items-center font-semibold text-primary underline underline-offset-4">
            Back to Academy courses
          </Link>
        </div>
      </section>
    </main>
  );
}
