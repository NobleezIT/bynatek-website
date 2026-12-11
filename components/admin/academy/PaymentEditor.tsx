import { readable, Status } from "./RecordPresentation";
import { formatAdminValue } from "@/lib/admin/date-time";
import Link from "next/link";
import { notFound } from "next/navigation";
import { requirePermission } from "@/lib/auth/server";
import { hasPermission } from "@/lib/auth/permissions";
import * as R from "@/lib/academy/reads";
import * as A from "@/app/admin/(protected)/academy/finance-actions";
import { getAcademyPaymentBalance } from "@/lib/academy/finance";
import { listCustomers } from "@/lib/customers/server";
import { Field, ManagementForm } from "./ManagementForm";
const opts=(xs:string[])=>xs.map(value=>({value,label:readable(value)}));
async function all<T>(load:(o:{limit:number;offset:number})=>Promise<T[]>){const result:T[]=[];for(let offset=0;;offset+=100){const rows=await load({limit:100,offset});result.push(...rows);if(rows.length<100)return result;}}
function submission(){return <input type="hidden" name="submission_id" value={crypto.randomUUID()}/>;}
export async function PaymentEditor({id}:{id?:string}){
 const staff=await requirePermission(id?"academy.payments.view":"academy.payments.record");
 if(id&&!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id))notFound();
 return <main className="mx-auto max-w-3xl space-y-5"><Link href="/admin/academy/payments" className="text-secondary underline">Back to payments</Link><h1 className="text-2xl font-bold text-primary">{id?"Payment details":"Record payment"}</h1>{id?<Details id={id} verify={hasPermission(staff.roles,"academy.payments.verify")} superAdmin={staff.roles.includes("super_admin")}/>:<Create full={staff.roles.includes("super_admin")||staff.roles.includes("academy_manager")}/>}</main>;
}
async function Create({full}:{full:boolean}){
 const customers=full?await all(o=>listCustomers({...o,department:"academy"})):await all(o=>listCustomers(o));
 const enrollmentCustomers=full?null:new Set((await all(R.listAcademyEnrollments)).map(x=>x.customer_id));
 const eligible=customers.filter(x=>full?x.access_level==="full"&&["active","prospect"].includes(x.status):enrollmentCustomers?.has(x.id));
 return <ManagementForm action={A.recordAcademyPaymentAction} label="Record payment">{submission()}<p className="text-sm">Record actual received funds only. Recording does not verify or allocate payment. {!full&&"This selector is limited to accessible customers with existing Academy enrolments."}</p><Field name="customer_id" label="Responsible customer" options={eligible.map(x=>({value:x.id,label:`${x.customer_reference} — ${x.organisation_name||x.full_name}`}))} required/><Field name="amount" label="Amount (NGN)" required/><Field name="method" label="Payment method" options={opts(["bank_transfer","cash","pos","other"])} required/><Field name="transaction_reference" label="External transaction reference"/><Field name="payment_date" label="Actual payment date" type="date" required/><Field name="notes" label="Recording notes" multiline/></ManagementForm>;
}
async function Details({id,verify,superAdmin}:{id:string;verify:boolean;superAdmin:boolean}){
 const r=(await R.listAcademyPayments({id}))[0];if(!r)notFound();
 const original=r.transaction_type==="payment";
 const balance=original?await getAcademyPaymentBalance(id):null;
 const ready=original&&r.verification_status==="verified";
 const pending=original&&r.verification_status==="pending_verification";
 const registrations=pending&&superAdmin
   ? (await all(R.listAcademyRegistrations)).filter(x=>x.customer_id===r.customer_id&&x.status==="approved")
   : [];
 const enrollments=ready&&verify?(await all(R.listAcademyEnrollments)).filter(x=>x.customer_id===r.customer_id&&!['cancelled','withdrawn'].includes(x.status)):[];
 const allocations=ready&&superAdmin?(await all(R.listAcademyAllocations)).filter(x=>x.payment_id===id&&x.allocation_type==="allocation"):[];
 return <><section className="rounded-xl border bg-white p-5 space-y-2"><h2 className="font-bold">{r.customer_name ?? "Payment"} — {r.payment_reference}</h2>{Object.entries(r).filter(([k])=>!["id","customer_id","original_payment_id"].includes(k)).map(([k,v])=><p key={k} className="break-words text-sm"><strong>{k.replaceAll("_"," ")}: </strong>{k==="verification_status"?<Status value={String(v)}/>:formatAdminValue(k,v)}</p>)}{balance&&<><h2 className="font-bold">Payment balance</h2>{Object.entries(balance).filter(([k])=>k!=="payment_id").map(([k,v])=><p key={k} className="text-sm"><strong>{k.replaceAll("_"," ")}: </strong>{String(v)}</p>)}</>}</section>{registrations.length>0&&<ManagementForm
          key={`combined-${r.updated_at}`}
          action={A.confirmAndAllocateAcademyPaymentAction}
          label="Confirm and allocate payment"
        >
          {submission()}
          <input type="hidden" name="id" value={id}/>
          <input type="hidden" name="expected_updated_at" value={r.updated_at}/>
          <Field name="registration_id" label="Approved registration" options={registrations.map(x=>({
            value:x.id, label:`${x.submitted_participant_name ?? x.submitted_full_name} — ${x.cohort_name ?? "Cohort"} — ${x.registration_reference}`,
          }))} required/>
          <Field name="amount" label="Allocation amount (NGN)" value={r.amount} required/>
          <Field name="notes" label="Evidence of received funds" required multiline/>
          <p className="text-sm">Confirm actual receipt of funds. An existing enrolment keeps its terms. A new enrolment uses the cohort’s standard terms. The seat is confirmed when the payment and capacity requirements are met.</p>
        </ManagementForm>}{verify&&pending&&<ManagementForm key={`verify-${r.updated_at}`} action={A.verifyAcademyPaymentAction} label="Save verification decision"><input type="hidden" name="id" value={id}/><input type="hidden" name="expected_updated_at" value={r.updated_at}/><Field name="status" label="Decision" options={opts(["verified","rejected"])} required/><Field name="notes" label="Verification evidence / notes" multiline required/></ManagementForm>}{verify&&ready&&Number(balance?.available_balance)>0&&<ManagementForm action={A.allocateAcademyPaymentAction} label="Allocate payment">{submission()}<input type="hidden" name="payment_id" value={id}/><Field name="enrollment_id" label="Matching customer enrolment" options={enrollments.map(x=>({value:x.id,label:`${x.learner_name ?? x.customer_name ?? "Customer"} — ${x.cohort_name ?? "Cohort"} — ${x.enrollment_reference} — ${x.status} — fee ${x.agreed_fee}`}))} required/><Field name="amount" label="Allocation amount (NGN)" required/><Field name="notes" label="Allocation notes" multiline/><p className="text-sm">Allocation confirms eligible enrolments automatically when the initial payment and seat requirements are met.</p></ManagementForm>}{superAdmin&&ready&&Number(balance?.net_payment)>0&&<ManagementForm action={A.reverseAcademyPaymentAction} label="Record reversal">{submission()}<input type="hidden" name="payment_id" value={id}/><p className="text-sm">Record a genuine reversal only. This does not transfer money. Specify original allocation IDs and amounts when reversing allocated funds.</p>{allocations.map(x=><p key={x.id} className="break-all text-sm">{x.learner_name ?? x.customer_name ?? "Customer"} — {x.cohort_name} — {x.enrollment_reference} — Allocation {x.id} — original amount {x.allocated_amount}</p>)}<Field name="amount" label="Reversal amount (NGN)" required/><Field name="reason" label="Reversal reason" required multiline/><Field name="allocations" label='Allocation reversals (JSON array of allocation_id and amount; [] for unallocated funds)' value="[]" required multiline/></ManagementForm>}</>;
}
