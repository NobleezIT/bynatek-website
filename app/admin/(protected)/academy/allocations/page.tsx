import Link from "next/link";
import { requirePermission } from "@/lib/auth/server";
import { listAcademyAllocations } from "@/lib/academy/reads";
import { RecordDirectory, type DirectoryParams } from "@/components/admin/academy/RecordDirectory";

export default async function Page({searchParams}: {searchParams: DirectoryParams}) {
  await requirePermission("academy.payments.view");
  return <RecordDirectory title="Allocations" slug="allocations" searchParams={searchParams} load={listAcademyAllocations} columns={[
    { label: "Payment ID", render: row => <Link className="text-secondary underline" href={`/admin/academy/payments?edit=${row.payment_id}`}>{row.payment_id}</Link> },
    { label: "Enrolment ID", render: row => <Link className="text-secondary underline" href={`/admin/academy/enrollments?edit=${row.enrollment_id}`}>{row.enrollment_id}</Link> },
    { label: "Type", render: row => row.allocation_type },
    { label: "Amount", render: row => row.allocated_amount },
  ]} />;
}
