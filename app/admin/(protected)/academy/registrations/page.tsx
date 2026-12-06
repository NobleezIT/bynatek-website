import Link from "next/link";
import { hasPermission } from "@/lib/auth/permissions";
import { PeopleEditor } from "@/components/admin/academy/PeopleEditor";
import { requirePermission } from "@/lib/auth/server";
import { listAcademyRegistrations } from "@/lib/academy/reads";
import { RecordDirectory, type DirectoryParams } from "@/components/admin/academy/RecordDirectory";

export default async function Page({searchParams}: {searchParams: DirectoryParams}) {
  const staff=await requirePermission("academy.registrations.view");
  const params=await searchParams;
  const create=hasPermission(staff.roles,"academy.registrations.create");
  const manage=hasPermission(staff.roles,"academy.registrations.review");
  if(manage&&typeof params.edit==="string")return <PeopleEditor kind="registrations" id={params.edit}/>;
  if(create&&params.create==="1")return <PeopleEditor kind="registrations"/>;
  return <RecordDirectory toolbar={create&&<Link className="inline-block rounded-lg bg-primary px-4 py-2 text-white" href="?create=1">Create registration</Link>} title="Registrations" slug="registrations" searchParams={searchParams} load={listAcademyRegistrations} columns={[
    { label: "Reference", render: row => row.registration_reference },
    { label: "Type", render: row => row.registration_type },
    { label: "Status", render: row => row.status },
    ...(manage?[{label:"Manage",render:(row:{id:string})=><Link className="text-secondary underline" href={`?edit=${row.id}`}>Manage</Link>}]:[]),
  ]} />;
}
