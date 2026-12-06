import Link from "next/link";
import { hasPermission } from "@/lib/auth/permissions";
import { PeopleEditor } from "@/components/admin/academy/PeopleEditor";
import { requirePermission } from "@/lib/auth/server";
import { listAcademyParticipants } from "@/lib/academy/reads";
import { RecordDirectory, type DirectoryParams } from "@/components/admin/academy/RecordDirectory";

export default async function Page({searchParams}: {searchParams: DirectoryParams}) {
  const staff=await requirePermission("academy.manage");
  const params=await searchParams;
  const create=hasPermission(staff.roles,"academy.enrollments.manage");
  const manage=hasPermission(staff.roles,"academy.enrollments.manage");
  if(manage&&typeof params.edit==="string")return <PeopleEditor kind="participants" id={params.edit}/>;
  if(create&&params.create==="1")return <PeopleEditor kind="participants"/>;
  return <RecordDirectory toolbar={create&&<Link className="inline-block rounded-lg bg-primary px-4 py-2 text-white" href="?create=1">Create participant</Link>} title="Participants" slug="participants" searchParams={searchParams} load={listAcademyParticipants} columns={[
    { label: "Reference", render: row => row.participant_reference },
    { label: "Type", render: row => row.participant_type },
    { label: "Age group", render: row => row.age_group },
    { label: "Status", render: row => row.is_active ? "Active" : "Inactive" },
    ...(manage?[{label:"Manage",render:(row:{id:string})=><Link className="text-secondary underline" href={`?edit=${row.id}`}>Manage</Link>}]:[]),
  ]} />;
}
