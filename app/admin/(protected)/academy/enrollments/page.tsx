import { RecordText, Status } from "@/components/admin/academy/RecordPresentation";
import { academyMoney } from "@/lib/academy/display";
import Link from "next/link";
import { hasPermission } from "@/lib/auth/permissions";
import { EnrollmentEditor } from "@/components/admin/academy/EnrollmentEditor";
import { requirePermission } from "@/lib/auth/server";
import { listAcademyEnrollments } from "@/lib/academy/reads";
import { RecordDirectory, type DirectoryParams } from "@/components/admin/academy/RecordDirectory";

export default async function Page({searchParams}: {searchParams: DirectoryParams}) {
  const staff=await requirePermission("academy.enrollments.view");
  const params=await searchParams;
  const manage=hasPermission(staff.roles,"academy.enrollments.manage");
  if(typeof params.edit==="string")return <EnrollmentEditor id={params.edit}/>;
  if(manage&&params.create==="1")return <EnrollmentEditor/>;
  return <RecordDirectory toolbar={manage&&<Link className="inline-block rounded-lg bg-primary px-4 py-2 text-white" href="?create=1">Create enrolment</Link>} title="Enrolments" slug="enrollments" searchParams={searchParams} load={listAcademyEnrollments} columns={[
{label:"Learner / customer",width:"28%",render:row=><RecordText primary={row.learner_name??row.customer_name??"Restricted"} reference={row.enrollment_reference}/>},{label:"Course / cohort",width:"29%",render:row=><RecordText primary={row.course_title??"—"} secondary={row.cohort_name}/>},{label:"Agreed fee",width:"16%",numeric:true,render:row=>academyMoney(row.agreed_fee,row.currency)},{label:"Status",width:"17%",render:row=><Status value={row.status}/>},{label:"Details",width:"10%",render:row=><Link className="text-secondary underline" href={`?edit=${row.id}`}>View</Link>},
]} />;
}
