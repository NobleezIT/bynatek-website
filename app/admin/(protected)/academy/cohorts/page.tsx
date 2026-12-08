import { RecordText, Status, readable } from "@/components/admin/academy/RecordPresentation";
import Link from "next/link";
import { hasPermission } from "@/lib/auth/permissions";
import { CatalogueEditor } from "@/components/admin/academy/CatalogueEditor";
import { requirePermission } from "@/lib/auth/server";
import { listAcademyCohorts } from "@/lib/academy/reads";
import { RecordDirectory, type DirectoryParams } from "@/components/admin/academy/RecordDirectory";

export default async function Page({searchParams}: {searchParams: DirectoryParams}) {
  const staff = await requirePermission("academy.cohorts.view");
  const manage = hasPermission(staff.roles, "academy.cohorts.manage");
  const params = await searchParams;
  if (manage && (params.create === "1" || typeof params.edit === "string")) return <CatalogueEditor kind="cohorts" id={typeof params.edit === "string" ? params.edit : undefined} roles={staff.roles} />;
  return <RecordDirectory toolbar={manage && <Link className="inline-block rounded-lg bg-primary px-4 py-2 text-white" href="?create=1">Create cohort</Link>} title="Cohorts" slug="cohorts" searchParams={searchParams} load={listAcademyCohorts} columns={[
{label:"Cohort",width:"48%",render:row=><RecordText primary={row.name} secondary={row.course_title} reference={row.cohort_reference}/>},{label:"Delivery",width:"14%",render:row=>readable(row.delivery_mode)},{label:"Capacity",width:"12%",render:row=>row.capacity},{label:"Status",width:"16%",render:row=><Status value={row.status}/>},
...(manage ? [{label: "Manage", width:"10%", render: (row: {id:string}) => <Link className="text-secondary underline" href={`?edit=${row.id}`}>Manage</Link>}] : []),
  ]} />;
}
