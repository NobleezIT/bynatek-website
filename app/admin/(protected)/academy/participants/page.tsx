import { RecordText, Status, readable } from "@/components/admin/academy/RecordPresentation";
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
{label:"Participant",width:"45%",render:row=><RecordText primary={row.learner_name??"Name unavailable"} secondary={row.customer_name!==row.learner_name?(row.customer_name??"Restricted"):undefined} reference={row.participant_reference}/>},{label:"Type / age",width:"28%",render:row=><RecordText primary={readable(row.participant_type)} secondary={readable(row.age_group)}/>},{label:"Status",width:"17%",render:row=><Status value={row.is_active?"active":"inactive"}/>},
...(manage?[{label:"Manage",width:"10%",render:(row:{id:string})=><Link className="text-secondary underline" href={`?edit=${row.id}`}>Manage</Link>}]:[]),
  ]} />;
}
