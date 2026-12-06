import Link from "next/link";
import { hasPermission } from "@/lib/auth/permissions";
import { PaymentEditor } from "@/components/admin/academy/PaymentEditor";
import { requirePermission } from "@/lib/auth/server";
import { listAcademyPayments } from "@/lib/academy/reads";
import { RecordDirectory, type DirectoryParams } from "@/components/admin/academy/RecordDirectory";

export default async function Page({searchParams}: {searchParams: DirectoryParams}) {
  const staff=await requirePermission("academy.payments.view");
  const params=await searchParams;
  const record=hasPermission(staff.roles,"academy.payments.record");
  if(typeof params.edit==="string")return <PaymentEditor id={params.edit}/>;
  if(record&&params.create==="1")return <PaymentEditor/>;
  return <RecordDirectory toolbar={record&&<Link className="inline-block rounded-lg bg-primary px-4 py-2 text-white" href="?create=1">Record payment</Link>} title="Payments" slug="payments" searchParams={searchParams} load={listAcademyPayments} columns={[
    { label: "Reference", render: row => row.payment_reference },
    { label: "Type", render: row => row.transaction_type },
    { label: "Amount", render: row => row.amount },
    { label: "Currency", render: row => row.currency },
    { label: "Verification", render: row => row.verification_status },
    { label: "Details", render: row => <Link className="text-secondary underline" href={`?edit=${row.id}`}>View / manage</Link> },
  ]} />;
}
