import Link from "next/link";
import { notFound } from "next/navigation";
import { getPublicCatalogue } from "@/lib/academy/public";
import PublicCourseCard from "@/components/academy/PublicCourseCard";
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
      <PublicCourseCard cohort={cohort} details />
      <RegistrationPreview cohortId={cohort.cohort_id} />
    </div>
  </main>;
}
