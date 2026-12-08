import { formatAdminValue } from "@/lib/admin/date-time";
import Link from "next/link";
import { notFound } from "next/navigation";
import { requirePermission } from "@/lib/auth/server";
import { hasPermission } from "@/lib/auth/permissions";
import * as R from "@/lib/academy/reads";
import * as A from "@/app/admin/(protected)/academy/finance-actions";
import { getAcademyEnrollmentFinancialSummary } from "@/lib/academy/finance";
import { ManagementForm, Field } from "./ManagementForm";
const opts=(xs:string[])=>xs.map(value=>({value,label:value.replaceAll("_"," ")}));
async function all<T>(load:(o:R.AcademyReadOptions)=>Promise<T[]>){const result:T[]=[];for(let offset=0;;offset+=100){const rows=await load({limit:100,offset});result.push(...rows);if(rows.length<100)return result;}}
export async function EnrollmentEditor({id}:{id?:string}){
 const staff=await requirePermission(id?"academy.enrollments.view":"academy.enrollments.manage");
 const manage=hasPermission(staff.roles,"academy.enrollments.manage");
 if(id&&!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id))notFound();
 return <main className="mx-auto max-w-3xl space-y-5"><Link href="/admin/academy/enrollments" className="text-secondary underline">Back to enrolments</Link><h1 className="text-2xl font-bold text-primary">{id?"Enrolment details":"Create enrolment"}</h1>{id?<Details id={id} manage={manage}/>:<Create discount={staff.roles.includes("super_admin")&&hasPermission(staff.roles,"academy.fees.manage")}/>}</main>;
}
async function Create({discount}:{discount:boolean}){
 const [regs,cohorts,enrollments]=await Promise.all([all(R.listAcademyRegistrations),all(R.listAcademyCohorts),all(R.listAcademyEnrollments)]);
 const used=new Set(enrollments.map(x=>x.registration_id));
 const available=regs.filter(x=>x.status==="approved"&&!used.has(x.id)&&cohorts.some(c=>c.id===x.cohort_id&&["registration_open","registration_closed"].includes(c.status)));
 if(!available.length)return <p>No eligible approved registrations. Check registration and cohort status.</p>;
 return <ManagementForm action={A.createAcademyEnrollmentAction} label="Create enrolment"><Field name="registration_id" label="Approved registration" options={available.map(x=>{const c=cohorts.find(c=>c.id===x.cohort_id)!;return {value:x.id,label:`${x.submitted_participant_name ?? x.submitted_full_name} — ${c.name} — ${x.registration_reference} — fee ${c.fee}; minimum ${c.minimum_initial_payment}`};})} required/>{discount?<><Field name="discount_amount" label="Discount amount" value="0" required/><Field name="discount_reason" label="Discount reason (required for nonzero discount)"/></>:<input type="hidden" name="discount_amount" value="0"/>}<Field name="instalments_allowed" label="Allow instalments" options={opts(["true","false"])} value="false" required/><Field name="required_initial_payment" label="Required initial payment (leave blank for full payment)"/><p className="text-sm">The financial agreement is immutable after creation. A pending enrolment does not automatically reserve a seat.</p></ManagementForm>;
}
async function Details({id,manage}:{id:string;manage:boolean}){
 const r=(await R.listAcademyEnrollments({id}))[0];if(!r)notFound();
 const summary=await getAcademyEnrollmentFinancialSummary(id);
 const version=<><input type="hidden" name="id" value={r.id}/><input type="hidden" name="expected_updated_at" value={r.updated_at}/></>;
 const transitions=r.status==="pending_confirmation"?["confirmed","cancelled"]:r.status==="confirmed"?["in_progress","withdrawn","cancelled"]:r.status==="in_progress"?["completed","withdrawn","cancelled"]:[];
 return <><section className="rounded-xl border bg-white p-5 space-y-2"><h2 className="font-bold">{r.learner_name ?? r.customer_name ?? "Enrolment"} — {r.enrollment_reference}</h2>{Object.entries(r).filter(([k])=>!["id","customer_id","registration_id","cohort_id"].includes(k)).map(([k,v])=><p key={k} className="text-sm"><strong>{k.replaceAll("_"," ")}: </strong>{formatAdminValue(k,v)}</p>)}<h2 className="font-bold">Financial summary</h2>{Object.entries(summary).filter(([k])=>k!=="enrollment_id").map(([k,v])=><p key={k} className="text-sm"><strong>{k.replaceAll("_"," ")}: </strong>{String(v)}</p>)}</section>{manage&&r.status==="pending_confirmation"&&<><ManagementForm key={`reserve-${r.updated_at}`} action={A.reserveAcademyEnrollmentAction} label="Reserve or extend seat">{version}<p>Capacity and reservation eligibility are checked by the database.</p></ManagementForm>{r.reserved_at&&!r.reservation_released_at&&<ManagementForm key={`release-${r.updated_at}`} action={A.releaseAcademyReservationAction} label="Release reservation">{version}<Field name="reason" label="Release reason" required multiline/></ManagementForm>}</>}{manage&&transitions.length>0&&<ManagementForm key={`transition-${r.updated_at}`} action={A.transitionAcademyEnrollmentAction} label="Change enrolment status">{version}<Field name="status" label="New status" options={opts(transitions)} required/><Field name="reason" label="Reason (required for cancellation or withdrawal)" multiline/><p className="text-sm">Confirmation requires the applicable payment threshold and capacity checks.</p></ManagementForm>}</>;
}
