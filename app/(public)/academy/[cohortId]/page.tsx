import Link from "next/link";
import { notFound } from "next/navigation";
import { getPublicCatalogue } from "@/lib/academy/public";
import PublicCourseCard from "@/components/academy/PublicCourseCard";
import { WhatsAppLink } from "@/components/services/WhatsAppLink";
import RegistrationPreview from "@/components/academy/RegistrationPreview";

export const dynamic = "force-dynamic";
export default async function CourseDetails({ params }: { params: Promise<{ cohortId: string }> }) {
  const { cohortId } = await params;
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(cohortId)) notFound();
  const catalogue = await getPublicCatalogue().catch(() => null);
  if (!catalogue) return <main className="mx-auto max-w-5xl px-6 py-16"><h1 className="text-2xl font-bold text-primary">Course details temporarily unavailable</h1><Link href="/academy" className="mt-4 inline-block underline">Return to Academy</Link></main>;
  const cohort = catalogue.find(item => item.cohort_id === cohortId);
  if (!cohort) notFound();
  return <main className="mx-auto max-w-6xl px-6 py-12 lg:px-8">
    <Link href="/academy" className="text-sm font-semibold text-secondary underline">Back to available courses</Link>
    <h1 className="mt-6 text-3xl font-bold text-primary">Course details and registration</h1>
    <div className="mt-8 grid items-start gap-8 lg:grid-cols-2">
      <div className="space-y-6">
        <PublicCourseCard cohort={cohort} details />
        <section className="rounded-2xl border border-border bg-white p-6">
          <h2 className="text-xl font-bold text-primary">Questions and payment</h2>
          <p className="mt-3 text-sm leading-relaxed text-muted">
            Apply using the form on this page. If a fee is due after review, message us on WhatsApp
            for bank-transfer details. Let us know when you’ve paid so we can verify the transfer.
          </p>
          <WhatsAppLink
            message={`Hi Bynatek, I have a question about enrolment or payment for ${cohort.course_title} (${cohort.cohort_name}).`}
            label="Chat about this course on WhatsApp"
            className="mt-4 inline-flex items-center gap-2 rounded-lg border border-primary px-4 py-2 text-sm font-semibold text-primary hover:bg-background"
          />
        </section>
      </div>
      <RegistrationPreview cohortId={cohort.cohort_id} />
    </div>
  </main>;
}
