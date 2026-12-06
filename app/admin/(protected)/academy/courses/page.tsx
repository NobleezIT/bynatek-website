import Link from "next/link";
import { hasPermission } from "@/lib/auth/permissions";
import { CatalogueEditor } from "@/components/admin/academy/CatalogueEditor";
import { requirePermission } from "@/lib/auth/server";
import { listAcademyCourses } from "@/lib/academy/reads";
import { RecordDirectory, type DirectoryParams } from "@/components/admin/academy/RecordDirectory";

export default async function Page({searchParams}: {searchParams: DirectoryParams}) {
  const staff = await requirePermission("academy.courses.view");
  const manage = hasPermission(staff.roles, "academy.courses.manage");
  const params = await searchParams;
  if (manage && (params.create === "1" || typeof params.edit === "string")) return <CatalogueEditor kind="courses" id={typeof params.edit === "string" ? params.edit : undefined} roles={staff.roles} />;
  return <RecordDirectory toolbar={manage && <Link className="inline-block rounded-lg bg-primary px-4 py-2 text-white" href="?create=1">Create course</Link>} title="Courses" slug="courses" searchParams={searchParams} load={listAcademyCourses} columns={[
    { label: "Title", render: row => row.title },
    { label: "Difficulty", render: row => row.difficulty_level },
    { label: "Status", render: row => row.status },
    ...(manage ? [{label: "Manage", render: (row: {id:string}) => <Link className="text-secondary underline" href={`?edit=${row.id}`}>Manage</Link>}] : []),
  ]} />;
}
