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
    { label: "Reference", render: row => row.enrollment_reference },
    { label: "Agreed fee", render: row => row.agreed_fee },
    { label: "Currency", render: row => row.currency },
    { label: "Status", render: row => row.status },
    { label: "Details", render: row => <Link className="text-secondary underline" href={`?edit=${row.id}`}>View / manage</Link> },
  ]} />;
}
