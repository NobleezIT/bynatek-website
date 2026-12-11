import Link from "next/link";
import type { PublicCohort } from "@/lib/academy/public";
const date = (value: string) => new Intl.DateTimeFormat("en-GB", { dateStyle: "medium", timeZone: "Africa/Lagos" }).format(new Date(value));
const money = (value: number) => new Intl.NumberFormat("en-NG", { style: "currency", currency: "NGN" }).format(value);
export default function PublicCourseCard({ cohort, details = false }: { cohort: PublicCohort; details?: boolean }) {
  return <article className="brand-card interactive-card flex flex-col">
    <p className="text-sm font-semibold text-secondary">{cohort.category_name}</p>
    <h3 className="mt-3 text-xl font-bold text-primary">{cohort.course_title}</h3>
    <p className="mt-2 text-sm text-muted">{cohort.short_description}</p>
    <p className="mt-4 font-semibold text-primary">{cohort.cohort_name}</p>
    <p className="mt-2 text-sm capitalize text-muted">{cohort.delivery_mode} · {cohort.difficulty_level.replaceAll("_", " ")}</p>
    <p className="mt-2 text-sm text-muted">{date(cohort.start_date)} – {date(cohort.end_date)}</p>
    <p className="mt-2 text-sm text-muted">Registration closes {date(cohort.registration_closes_at)} (WAT)</p>
    <div className="mt-auto pt-5">
      <p className="text-2xl font-bold text-primary">{money(cohort.fee)}</p>
      {cohort.instalments_allowed && <p className="mt-1 text-sm text-muted">Instalments available · Initial payment {money(cohort.minimum_initial_payment)}</p>}
      {!details && <Link href={`/academy/${cohort.cohort_id}`} className="brand-action brand-action-primary mt-5">View course and apply online</Link>}
    </div>
  </article>;
}
