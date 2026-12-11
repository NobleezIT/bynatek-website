import Link from "next/link";
import { requirePermission } from "@/lib/auth/server";
import { listCustomers, countCustomers } from "@/lib/customers/server";
import { CustomerOperationError } from "@/lib/customers/rpc";
import { CUSTOMER_DEPARTMENTS, CUSTOMER_STATUSES } from "@/lib/customers/constants";
import type { Customer } from "@/lib/customers/types";

const base = "/admin/customers";
const control = "rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm focus-visible:outline-2 focus-visible:outline-secondary";
const label = (s: string) => s.replace(/_/g, " ").replace(/^./, c => c.toUpperCase());
export default async function CustomersPage({searchParams}: {searchParams: Promise<Record<string,string|string[]|undefined>>}) {
  const staff = await requirePermission("customers.view");
  const params = await searchParams;
  const single = (key: string) => typeof params[key] === "string" ? params[key] as string : "";
  const superAdmin = staff.roles.includes("super_admin");
  const departments = CUSTOMER_DEPARTMENTS.filter(d => superAdmin || (d === "academy" && staff.roles.includes("academy_manager")) || ((d === "professional_services" || d === "it_solutions") && staff.roles.includes("services_manager")) || (d === "find_an_expert" && staff.roles.includes("expert_coordinator")) || (d === "finance" && staff.roles.includes("finance_officer")));
  const fullAccess = superAdmin || staff.roles.some(r => ["academy_manager","services_manager","expert_coordinator"].includes(r));
  const search = single("search").trim().slice(0,150).replace(/\0/g, "");
  const status = fullAccess ? CUSTOMER_STATUSES.find(s => s === single("status")) ?? null : null;
  const department = departments.find(d => d === single("department")) ?? null;
  const rawPage = Number(single("page"));
  const page = Number.isSafeInteger(rawPage) && rawPage >= 1 && rawPage <= 1000000 ? rawPage : 1;
  const size = 25;
  let rows: Customer[] = [];
  let count: number | null = null;
  let failed = false;
  try { rows = await listCustomers({search,status,department,limit:size+1,offset:(page-1)*size}); }
  catch (error) { if (!(error instanceof CustomerOperationError)) throw error; failed = true; }
  try { count = await countCustomers(); }
  catch (error) { if (!(error instanceof CustomerOperationError)) throw error; }
  const href = (p: number) => { const q = new URLSearchParams(); if(search) q.set("search",search); if(status) q.set("status",status); if(department) q.set("department",department); q.set("page",String(p)); return `${base}?${q}`; };
  return <main className="mx-auto max-w-[1600px] space-y-6">
    <header className="flex flex-wrap items-start justify-between gap-4"><div><h1 className="text-2xl font-bold text-primary sm:text-3xl">Customers</h1><p className="mt-2 text-sm text-slate-500">View customer records within your authorised access scope.</p></div><div className="flex flex-wrap gap-3"><Link href={`${base}/enquiries`} className={control}>Contact enquiries</Link>{fullAccess && <Link href={`${base}/registrations`} className="rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white">Register customer</Link>}{superAdmin && <Link href={`${base}/new`} className={control}>Add without department</Link>}</div></header>
    <section className="rounded-xl border border-slate-200 bg-white p-5 shadow-sm"><p className="text-sm text-slate-500">Total customers in your scope (excluding archived)</p><p className="mt-2 text-3xl font-bold text-primary">{count ?? "Unavailable"}</p></section>
    <section className="rounded-xl border border-slate-200 bg-white p-4 shadow-sm sm:p-6">
      <form method="get" action={base} className="flex flex-wrap items-end gap-3">
        <label className="flex min-w-0 flex-1 flex-col gap-1 text-sm font-medium">Search<input name="search" defaultValue={search} maxLength={150} placeholder="Name, reference, email or phone" className={control}/></label>
        {fullAccess && <label className="flex flex-col gap-1 text-sm font-medium">Status<select name="status" defaultValue={status ?? ""} className={control}><option value="">All statuses</option>{CUSTOMER_STATUSES.map(s=><option key={s} value={s}>{label(s)}</option>)}</select></label>}
        <label className="flex flex-col gap-1 text-sm font-medium">Department<select name="department" defaultValue={department ?? ""} className={control}><option value="">All authorised</option>{departments.map(d=><option key={d} value={d}>{label(d)}</option>)}</select></label>
        <button className="rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white focus-visible:outline-2 focus-visible:outline-secondary">Search</button><Link href={base} className={control}>Reset</Link>
      </form>
      {failed ? <p role="alert" className="mt-6 rounded-lg bg-red-50 p-4 text-sm text-red-800">Unable to load customers. Please try again.</p> : rows.length === 0 ? <p className="mt-6 rounded-lg bg-slate-50 p-8 text-center text-sm text-slate-600">No customers found.</p> : <div className="mt-6 overflow-x-auto"><table className="w-full text-left text-sm"><caption className="sr-only">Customer directory</caption><thead className="bg-slate-50 text-slate-600"><tr>{["Reference","Customer","Contact","Status"].map(h=><th key={h} scope="col" className="px-3 py-3">{h}</th>)}</tr></thead><tbody>{rows.slice(0,size).map(c=><tr key={c.id} className="border-b border-slate-200"><td className="whitespace-nowrap px-3 py-4 font-medium text-primary"><Link className="underline underline-offset-4" href={`${base}/${c.id}`}>{c.customer_reference}</Link></td><td className="px-3 py-4 break-words">{c.full_name}{c.organisation_name && <div className="text-xs text-slate-500">{c.organisation_name}</div>}</td><td className="px-3 py-4 break-all">{c.email ?? "—"}<div>{c.phone}</div></td><td className="px-3 py-4">{c.access_level === "full" ? label(c.status) : "Restricted"}</td></tr>)}</tbody></table></div>}
      {!failed && <nav aria-label="Customer pages" className="mt-5 flex flex-wrap items-center justify-between gap-3 text-sm"><span>Page {page} · {Math.min(rows.length,size)} records</span><div className="flex gap-2">{page>1 && <Link className={control} href={href(page-1)}>Previous</Link>}{rows.length>size && <Link className={control} href={href(page+1)}>Next</Link>}</div></nav>}
    </section>
  </main>;
}
