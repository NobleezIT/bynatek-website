import { RecordText, Status, readable } from "@/components/admin/academy/RecordPresentation";
import { academyMoney } from "@/lib/academy/display";
import { formatAdminValue } from "@/lib/admin/date-time";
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
{label:"Customer / payment",width:"36%",render:row=><RecordText primary={row.customer_name??"Restricted"} secondary={row.transaction_reference} reference={row.payment_reference}/>},{label:"Date / type",width:"20%",render:row=><RecordText primary={formatAdminValue("payment_date",row.payment_date)} secondary={readable(row.transaction_type)}/>},{label:"Amount",width:"17%",numeric:true,render:row=>academyMoney(row.amount,row.currency)},{label:"Verification",width:"17%",render:row=><Status value={row.verification_status}/>},{label:"Details",width:"10%",render:row=><Link className="text-secondary underline" href={`?edit=${row.id}`}>View</Link>},
]} />;
}
