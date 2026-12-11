import Link from "next/link";
import { redirect } from "next/navigation";
import { requireStaff } from "@/lib/auth/server";
import { hasPermission } from "@/lib/auth/permissions";
import type { ServiceDepartment } from "@/lib/services/types";
export const departmentTitle = (d: ServiceDepartment) => d === "professional_services" ? "Professional Services" : "IT Solutions";
export const departmentPath = (d: ServiceDepartment) => d === "professional_services" ? "/admin/services" : "/admin/it-solutions";
export default async function Workspace({department}: {department: ServiceDepartment}) {
 const staff = await requireStaff();
 const can = (p: Parameters<typeof hasPermission>[1]) => hasPermission(staff.roles,p);
 if (!can("services.catalog.manage") && !can("services.requests.view") && !can("services.finance.view")) redirect("/admin/unauthorised");
 return <main className="mx-auto max-w-[1600px] space-y-6">
 <header className="rounded-2xl bg-gradient-to-r from-primary to-navy p-6 text-white sm:p-8"><p className="text-sm text-sky-200">BYNATEK DIGITAL LIMITED</p><h1 className="mt-3 text-3xl font-bold">{departmentTitle(department)}</h1><p className="mt-2 text-sm">Departmental service operations within your authorised scope.</p></header>
 <section className="grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
 {can("services.catalog.manage") && [["categories","Categories","Manage service classification"],["catalogue","Service catalogue","Manage offerings and publication status"]].map(([slug,title,description]) => <Link key={slug} href={`${departmentPath(department)}/${slug}`} className="rounded-xl border border-slate-200 bg-white p-5 shadow-sm hover:border-secondary"><h2 className="font-semibold text-primary">{title}</h2><p className="mt-2 text-sm text-slate-600">{description}</p></Link>)}
 {can("services.requests.view") && <Link href={`${departmentPath(department)}/requests`} className="rounded-xl border border-slate-200 bg-white p-5 shadow-sm hover:border-secondary"><h2 className="font-semibold text-primary">Service requests</h2><p className="text-sm text-slate-600">Review requests, link customers and record notes.</p></Link>}
 {can("services.requests.view") && [["quotations","Quotations"],["delivery","Delivery management"]].map(([slug,title])=><Link key={slug} href={`${departmentPath(department)}/${slug}`} className="rounded-xl border border-slate-200 bg-white p-5"><h2 className="font-semibold text-primary">{title}</h2></Link>)}
 {can("services.finance.view") && <Link href={`${departmentPath(department)}/payments`} className="rounded-xl border border-slate-200 bg-white p-5"><h2 className="font-semibold text-primary">Payments and financial summaries</h2></Link>}
 </section></main>;
}
