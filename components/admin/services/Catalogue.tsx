import Link from "next/link";
import { requirePermission } from "@/lib/auth/server";
import { listServiceCategories, listServiceCatalog } from "@/lib/services/reads";
import type { ServiceDepartment, ServiceRow } from "@/lib/services/types";
import * as A from "@/app/admin/(protected)/services/actions";
import { Field } from "@/components/admin/academy/ManagementForm";
import { Status } from "@/components/admin/academy/RecordPresentation";
import { CatalogueForm } from "./CatalogueForm";
import { departmentPath, departmentTitle } from "./Workspace";
export type Params = Promise<Record<string,string|string[]|undefined>>;
const str = (r:ServiceRow,k:string) => String(r[k]??"");
const arr = (r:ServiceRow,k:string) => Array.isArray(r[k]) ? (r[k] as unknown[]).map(String) : [];
const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
export default async function Catalogue({department,kind,searchParams}:{department:ServiceDepartment;kind:"categories"|"catalogue";searchParams:Params}) {
 await requirePermission("services.catalog.manage");
 const p=await searchParams, category=kind==="categories", base=departmentPath(department), back=`${base}/${kind}`;
 const load=category?listServiceCategories:listServiceCatalog;
 const edit=typeof p.edit==="string" && uuid.test(p.edit)?p.edit:undefined;
 const create=p.create==="1" && !edit;
 const offset=typeof p.offset==="string" && /^\d+$/.test(p.offset) && Number(p.offset)<=2147483600?Number(p.offset):0;
 const rows=await load({department,id:edit,limit:edit?1:26,offset:edit?0:offset});
 const row=edit?rows[0]:{};
 const templates=department==="professional_services"?["data-analytics","research-support","business-registration","business-consultancy"]:["computer-support","networking","web-solutions","it-consultancy"];
 const title=category?"Categories":"Service catalogue";
 const categories:ServiceRow[]=[];
 if (!category && (create||edit)) { for(let i=0;;i+=100){const batch=await listServiceCategories({department,limit:100,offset:i});categories.push(...batch);if(batch.length<100)break;} }
 return <main className="mx-auto max-w-[1600px] space-y-5"><Link href={base} className="text-sm text-secondary underline">{departmentTitle(department)}</Link><h1 className="text-2xl font-bold text-primary">{title}</h1>
 {(create||edit)? <><Link href={back} className="text-secondary underline">Back to directory</Link>{!row?<p>Record unavailable in this department.</p>:<>
 <CatalogueForm key={edit??"create"} action={category?(edit?A.updateServiceCategoryAction:A.createServiceCategoryAction):(edit?A.updateServiceCatalogEntryAction:A.createServiceCatalogEntryAction)} fixed={edit?{id:edit,expected_updated_at:str(row,"updated_at")}:{department}} label={edit?"Save changes":"Create record"} back={back}>
 <Field name="name" label="Name" value={str(row,"name")} required/><Field name="slug" label="Slug" value={str(row,"slug")} required/><Field name="description" label="Description" value={str(row,"description")} multiline/><Field name="display_order" label="Display order" type="number" value={str(row,"display_order")||"0"} required/>
 {!category&&<><Field name="category_id" label="Category" value={str(row,"category_id")} required options={categories.filter(c=>c.is_active===true||str(c,"id")===str(row,"category_id")).map(c=>({value:str(c,"id"),label:str(c,"name")+(c.is_active?"":" (inactive)")}))}/><Field name="features" label="Features (one per line)" multiline value={arr(row,"features").join("\n")}/><Field name="form_template" label="Approved form template" required value={str(row,"form_template")} options={templates.map(t=>({value:t,label:t.replaceAll("-"," ")}))}/><Field name="delivery_modes" label="Delivery modes" required value={arr(row,"delivery_modes").join(",")} options={[{value:"remote",label:"Remote"},{value:"onsite",label:"Onsite"},{value:"remote,onsite",label:"Remote and onsite"}]}/></>}
 </CatalogueForm>
 {edit&&<CatalogueForm key={`status-${edit}`} action={category?A.setServiceCategoryActiveAction:A.setServiceCatalogStatusAction} fixed={{id:edit,expected_updated_at:str(row,"updated_at"),...(category?{is_active:!row.is_active}:{})}} label={category?(row.is_active?"Deactivate category":"Activate category"):"Change publication status"} back={back}>{!category&&<Field name="status" label="New status" required options={["draft","published","archived"].filter(s=>s!==row.status).map(s=>({value:s,label:s}))}/>}<p className="text-sm text-slate-600">Current status: {category?(row.is_active?"Active":"Inactive"):str(row,"status")}. Existing database transition rules apply. Reload after saving.</p></CatalogueForm>}
 </>}</>:<><Link href={`${back}?create=1`} className="inline-block rounded-lg bg-primary px-4 py-2 text-white">Create {category?"category":"service"}</Link>
 {rows.length===0&&<p className="rounded-xl bg-white p-5">No records on this page.</p>}
 <div className="hidden overflow-x-auto rounded-xl border border-slate-200 bg-white md:block"><table className="w-full text-left text-sm"><thead className="bg-slate-50"><tr>{["Name",...(category?[]:["Category","Delivery"]),"Order","Status","Action"].map(h=><th key={h} className="p-3">{h}</th>)}</tr></thead><tbody>{rows.slice(0,25).map(r=><tr key={str(r,"id")} className="border-t border-slate-200"><td className="p-3 font-medium text-primary [overflow-wrap:anywhere]">{str(r,"name")}<div className="text-xs font-normal text-slate-500">{str(r,"slug")}</div></td>{!category&&<><td className="p-3">{str(r,"category_name")}</td><td className="p-3">{arr(r,"delivery_modes").join(", ")}</td></>}<td className="p-3">{str(r,"display_order")}</td><td className="p-3"><Status value={category?(r.is_active?"active":"inactive"):str(r,"status")}/></td><td className="p-3"><Link className="text-secondary underline" href={`${back}?edit=${str(r,"id")}`}>Manage</Link></td></tr>)}</tbody></table></div>
 <div className="grid gap-3 md:hidden">{rows.slice(0,25).map(r=><article key={str(r,"id")} className="space-y-2 rounded-xl border border-slate-200 bg-white p-4 [overflow-wrap:anywhere]"><h2 className="font-semibold text-primary">{str(r,"name")}</h2><p className="text-xs text-slate-500">{str(r,"slug")}</p>{!category&&<p className="text-sm">{str(r,"category_name")} · {arr(r,"delivery_modes").join(", ")}</p>}<p className="text-sm">Order: {str(r,"display_order")}</p><Status value={category?(r.is_active?"active":"inactive"):str(r,"status")}/><div><Link className="text-secondary underline" href={`${back}?edit=${str(r,"id")}`}>Manage</Link></div></article>)}</div>
 <nav aria-label="Pagination" className="flex flex-wrap gap-4 text-sm">{offset>0&&<Link href={`${back}?offset=${Math.max(0,offset-25)}`}>Previous</Link>}{rows.length>25&&<Link href={`${back}?offset=${offset+25}`}>Next</Link>}</nav></>}
 </main>;
}
