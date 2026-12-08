import { RecordText, readable, compact } from "@/components/admin/academy/RecordPresentation";
import { academyMoney } from "@/lib/academy/display";
import Link from "next/link";
import { requirePermission } from "@/lib/auth/server";
import { listAcademyAllocations } from "@/lib/academy/reads";
import { RecordDirectory, type DirectoryParams } from "@/components/admin/academy/RecordDirectory";

export default async function Page({searchParams}: {searchParams: DirectoryParams}) {
  await requirePermission("academy.payments.view");
  return <RecordDirectory title="Allocations" slug="allocations" searchParams={searchParams} load={listAcademyAllocations} columns={[
{label:"Learner / course",width:"40%",render:row=><RecordText primary={row.learner_name??row.customer_name??"Restricted"} secondary={<>{row.course_title}<br/>{row.cohort_name}</>}/>},{label:"Payment",width:"23%",render:row=><Link className="text-secondary underline" href={`/admin/academy/payments?edit=${row.payment_id}`} title={row.payment_reference??undefined}>{compact(row.payment_reference)}{row.transaction_reference&&<span className="block text-xs text-slate-600">{row.transaction_reference}</span>}</Link>},{label:"Enrolment",width:"19%",render:row=><Link className="text-secondary underline" href={`/admin/academy/enrollments?edit=${row.enrollment_id}`} title={row.enrollment_reference??undefined}>{compact(row.enrollment_reference)}</Link>},{label:"Amount / type",width:"18%",numeric:true,render:row=><RecordText primary={academyMoney(row.allocated_amount,row.currency)} secondary={readable(row.allocation_type)}/>},
]} />;
}
