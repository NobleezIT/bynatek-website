import { randomUUID } from "node:crypto";
import Link from "next/link";
import { readable, Status } from "@/components/admin/academy/RecordPresentation";
import { requirePermission } from "@/lib/auth/server";
import { listRegistrationRequests } from "@/lib/customers/registrations";
import {
  REGISTRATION_DEPARTMENTS,
  REGISTRATION_STATUSES,
} from "@/lib/customers/constants";
import RegistrationForm from "@/components/admin/customers/RegistrationForm";
import { CustomerOperationError } from "@/lib/customers/rpc";
export default async function Page({
  searchParams,
}: {
  searchParams: Promise<Record<string, string | string[] | undefined>>;
}) {
  const staff = await requirePermission("customers.create");
  const admin = staff.roles.includes("super_admin");
  const q = await searchParams;
  const status =
    q.status === "all"
      ? null
      : (REGISTRATION_STATUSES.find((s) => s === q.status) ??
        "review_required");
  const n = Number(q.page);
  const page = Number.isSafeInteger(n) && n > 0 && n <= 1000000 ? n : 1;
  const departments = REGISTRATION_DEPARTMENTS.filter(
    (d) =>
      admin ||
      (d === "academy" && staff.roles.includes("academy_manager")) ||
      ((d === "professional_services" || d === "it_solutions") &&
        staff.roles.includes("services_manager")) ||
      (d === "find_an_expert" && staff.roles.includes("expert_coordinator")),
  );
  try {
    const rows = await listRegistrationRequests({
      status,
      limit: 26,
      offset: (page - 1) * 25,
    });
    const href = (p: number) => `?page=${p}&status=${status ?? "all"}`;
    return (
      <main className="mx-auto max-w-5xl space-y-6">
        <Link href="/admin/customers" className="text-secondary underline">
          Back to customers
        </Link>
        <h1 className="text-3xl font-bold text-primary">
          Registration requests
        </h1>
        <RegistrationForm
          departments={departments}
          initialSubmissionKey={randomUUID()}
        />
        <form method="get" className="flex gap-3">
          <label>
            Status{" "}
            <select
              name="status"
              defaultValue={status ?? "all"}
              className="rounded border p-2"
            >
              <option value="review_required">Needs review</option>
              <option value="all">All registrations</option>
              {REGISTRATION_STATUSES.map((s) => (
                <option key={s} value={s}>{readable(s)}</option>
              ))}
            </select>
          </label>
          <button className="rounded bg-primary px-4 text-white">Filter</button>
        </form>
        {rows.length === 0 && <p>No registration requests found.</p>}
        {rows.slice(0, 25).map((r) => (
          <section
            key={r.id}
            className="space-y-3 rounded-xl border border-slate-200 bg-white p-5"
          >
            <h2 className="font-semibold text-primary">
              {r.full_name}
            </h2>
            <Status value={r.status} />
            <p>
              {[r.organisation_name, readable(r.department)].filter(Boolean).join(" · ")}
            </p>
            <p>
              {r.email} · {r.phone}
            </p>
            <p>
              {r.state} {r.city}
            </p>
            {r.review_notes && <p>{r.review_notes}</p>}
            {r.customer_id && (
              <Link
                className="underline"
                href={`/admin/customers/${r.customer_id}`}
              >
                View customer
              </Link>
            )}
            {(r.status === "pending" || r.status === "under_review") && (
              <RegistrationForm
                key={`${r.id}:${r.updated_at}`}
                request={r}
                admin={admin}
                canCancel={
                  admin ||
                  (r.status === "pending" && r.requested_by === staff.id)
                }
              />
            )}
          </section>
        ))}
        <nav className="flex gap-4">
          {page > 1 && <Link href={href(page - 1)}>Previous</Link>}
          {rows.length > 25 && <Link href={href(page + 1)}>Next</Link>}
        </nav>
      </main>
    );
  } catch (e) {
    if (e instanceof CustomerOperationError)
      return <p role="alert">Unable to load registration requests.</p>;
    throw e;
  }
}
