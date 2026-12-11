import Link from "next/link";
import { serviceWebFormsEnabled } from "@/lib/services/web-forms";
import {requirePermission} from "@/lib/auth/server";
import {hasPermission} from "@/lib/auth/permissions";
import * as R from "@/lib/services/reads";
import * as A from "@/app/admin/(protected)/services/actions";
import {Field} from "@/components/admin/academy/ManagementForm";
import {readable,Status} from "@/components/admin/academy/RecordPresentation";
import {formatAdminValue} from "@/lib/admin/date-time";
import {departmentPath,departmentTitle} from "./Workspace";
import {callRpc} from "@/lib/customers/rpc";
import {PaymentProofs} from "./PaymentProofs";
import {OperationsForm as Form} from "./OperationsForm";
import type {ServiceDepartment,ServiceRow} from "@/lib/services/types";
import type {Params} from "./Catalogue";
const s=(r:ServiceRow,k:string)=>String(r[k]??"");
const opts=(a:string[])=>a.map(value=>({value,label:readable(value)}));
const money=(v:unknown)=>new Intl.NumberFormat('en-NG',{style:'currency',currency:'NGN'}).format(Number(v??0));
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const fixed=(r:ServiceRow)=>({id:s(r,'id'),expected_updated_at:s(r,'updated_at')});
const statusFields=new Set(["status","verification_status","payment_status"]);
const link='text-secondary underline break-all';
function Data({row,fields}:{row:ServiceRow;fields:string[]}){return <dl className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">{fields.map(k=><div key={k} className="min-w-0"><dt className="text-xs text-slate-500 capitalize">{k.replaceAll('_',' ')}</dt><dd className="break-words whitespace-pre-wrap text-sm">{statusFields.has(k)?<Status value={s(row,k)}/>: /amount|subtotal|balance|shortfall|net_paid|quotation_total|required_initial_payment|unit_price|line_total/.test(k)?money(row[k]):formatAdminValue(k,row[k])}</dd></div>)}</dl>}
export default async function Operations({department,searchParams,mode}:{department:ServiceDepartment;searchParams:Params;mode:'quotations'|'delivery'|'payments'}){
 const staff=await requirePermission(mode==='payments'?'services.finance.view':'services.requests.view');
 const can=(p:Parameters<typeof hasPermission>[1])=>hasPermission(staff.roles,p);
 const p=await searchParams,base=departmentPath(department),back=`${base}/${mode}`;
 const id=typeof p.id==='string'&&uuid.test(p.id)?p.id:undefined;
 const offset=typeof p.offset==='string'&&/^\d+$/.test(p.offset)&&Number(p.offset)<2147483600?Number(p.offset):0;
 const args={department,id,limit:id?1:26,offset:id?0:offset};
 const rows=await (mode==='quotations'?R.listServiceQuotations:mode==='delivery'?R.listServiceRequests:R.listServicePayments)(args);
 const r=id?rows[0]:undefined,detail=`${back}?id=${id}`;
 const summaries=mode==='payments'?await R.listServiceFinancialSummaries({department,limit:26,offset}):[];
 const proofs = summaries.length
   ? await callRpc<{id:string; quotation_id:string; uploaded_at:string}[]>("services.finance.view", "list_service_payment_proofs", {
       p_department: department, p_quotation_ids: summaries.slice(0,25).map(q=>q.id),
     })
   : [];
 const customerSummaries:ServiceRow[]=[];
 if(r&&mode==='payments') for(let i=0;;i+=100){const batch=await R.listServiceFinancialSummaries({department,limit:100,offset:i});customerSummaries.push(...batch.filter(q=>q.customer_id===r.customer_id));if(batch.length<100)break;}
 const allocations=r&&mode==='payments'?await R.listServicePaymentAllocations({department,parent_id:id,limit:100}):[];
 const items=r&&mode==='quotations'?await R.listServiceQuotationItems({department,parent_id:id,limit:100}):[];
 const quoteManage=can('services.quotations.manage');
 const unsettledQuotations=customerSummaries.filter(q=>Number(q.outstanding_balance)>0);
 const quotationOptions=unsettledQuotations.map(q=>({
   value:s(q,'id'),label:`${s(q,'quotation_reference')} — ${money(q.outstanding_balance)} outstanding`,
 }));
 const status=r?s(r,'status'):'';
 const deliveryTargets:Record<string,string[]>={accepted:['in_progress','on_hold'],in_progress:['on_hold','completed'],on_hold:['in_progress'],completed:['closed']};
 return <main className="mx-auto max-w-[1600px] space-y-5"><Link href={base} className={link}>{departmentTitle(department)}</Link><h1 className="text-2xl font-bold capitalize text-primary">{mode==='payments'?'Payments and financial summaries':mode}</h1>
 {id&&<Link href={back} className={link}>Back to directory</Link>}
 {mode==='quotations'&&quoteManage&&!id&&<Link href={`${base}/requests`} className={link}>Prepare quotations from a request</Link>}
 {mode==='payments'&&!id&&<><h2 className="font-semibold">Accepted quotation financial summaries</h2>{summaries.slice(0,25).map(q=><section key={s(q,'id')} className="rounded-xl border bg-white p-4 space-y-3"><Data row={q} fields={['quotation_reference','request_reference','quotation_total','required_initial_payment','net_paid','outstanding_balance','initial_payment_shortfall','payment_status']}/><PaymentProofs department={department} quotationId={s(q,'id')}
      proofs={proofs.filter(proof=>proof.quotation_id===q.id)}
      canIssue={serviceWebFormsEnabled()&&can('services.payments.record')&&Number(q.outstanding_balance)>0}/>{can('services.payments.record')&&<details><summary className={link}>Record payment for this customer</summary><Form action={A.recordServicePaymentAction} fixed={{department,customer_id:s(q,'customer_id')}} submission label="Record payment" back={back}><Field name="amount" label="Amount (NGN)" required/><Field name="method" label="Payment method" options={opts(['bank_transfer','cash','pos','other'])} required/><Field name="transaction_reference" label="Transaction reference"/><Field name="date" label="Payment date" type="date" required/><Field name="notes" label="Recording notes" multiline/></Form></details>}</section>)}</>}
 {!id&&<><h2 className="font-semibold">Directory</h2><div className="grid gap-3 lg:grid-cols-2">{rows.slice(0,25).map(x=><section key={s(x,'id')} className="rounded-xl border bg-white p-4 space-y-3"><Data row={x} fields={mode==='quotations'?['quotation_reference','request_reference','revision_number','status','total_amount']:mode==='delivery'?['request_reference','service_name','submitted_full_name','status']:['payment_reference','transaction_type','amount','verification_status','available_amount']}/><Link className={link} href={`${back}?id=${s(x,'id')}`}>Open record</Link>{mode==='delivery'&&quoteManage&&s(x,'customer_id')&&['quotation_pending','quoted'].includes(s(x,'status'))&&<p><Link className={link} href={`${base}/requests?id=${s(x,'id')}`}>Prepare quotation / revision</Link></p>}</section>)}</div>{!rows.length&&<p>No records found.</p>}<nav className="flex gap-4">{offset>0&&<Link className={link} href={`${back}?offset=${Math.max(0,offset-25)}`}>Previous</Link>}{(rows.length>25||summaries.length>25)&&<Link className={link} href={`${back}?offset=${offset+25}`}>Next</Link>}</nav></>}
 {id&&!r&&<p>Record unavailable in this department.</p>}
 {r&&mode==='quotations'&&<><Data row={r} fields={['quotation_reference','request_reference','revision_number','status','scope_of_work','delivery_timeframe','terms','payment_terms','valid_until','subtotal','discount_amount','tax_amount','total_amount','required_initial_payment','acceptance_method','acceptance_evidence','status_reason']}/><h2 className="font-semibold">Items</h2>{items.map(x=><Data key={s(x,'id')} row={x} fields={['description','quantity','unit_price','line_total']}/>)}{quoteManage&&['draft','issued'].includes(status)&&<Link className={link} href={`${base}/requests?id=${s(r,'service_request_id')}`}>Open request to issue or record acceptance</Link>}{quoteManage&&['draft','issued'].includes(status)&&<Form action={A.resolveServiceQuotationAction} fixed={{...fixed(r),method:null,evidence:null}} label="Resolve quotation" back={detail}><Field name="status" label="Resolution" options={opts(status==='draft'?['withdrawn']:['declined','expired','withdrawn'])} required/><Field name="reason" label="Reason" multiline required/></Form>}</>}
 {r&&mode==='delivery'&&<><Data row={r} fields={['request_reference','service_name','submitted_full_name','status','status_reason','completed_at','closed_at']}/><Link className={link} href={`${base}/requests?id=${id}`}>Full request and notes</Link>{can('services.delivery.manage')&&deliveryTargets[status]&&<Form key={s(r,'updated_at')} action={A.transitionServiceDeliveryAction} fixed={fixed(r)} label="Update delivery status" back={detail}><Field name="status" label="Next status" options={opts(deliveryTargets[status])} required/><Field name="reason" label="Reason / completion evidence" multiline required/></Form>}{can('services.delivery.manage')&&['accepted','in_progress','on_hold','completed'].includes(status)&&<Form action={A.addServiceDeliveryNoteAction} fixed={fixed(r)} label="Add delivery note" back={detail}><Field name="note" label="Delivery note" multiline required/></Form>}</>}
 {r&&mode==='payments'&&<><Data row={r} fields={['payment_reference','transaction_type','amount','available_amount','payment_method','transaction_reference','payment_date','verification_status','recording_notes','verification_notes','reversal_reason']}/>{staff.roles.includes('super_admin')&&s(r,'verification_status')==='pending_verification'
      &&s(r,'transaction_type')==='payment'&&quotationOptions.length>0&&<Form
      action={A.confirmAndAllocateServicePaymentAction} fixed={fixed(r)} submission
      label="Confirm and allocate payment" back={detail}>
      <Field name="quotation_id" label="Accepted quotation" options={quotationOptions} required/>
      <Field name="amount" label="Allocation amount (NGN)" value={s(r,'amount')} required/>
      <Field name="notes" label="Evidence of received funds" multiline required/>
    </Form>}{can('services.payments.verify')&&s(r,'verification_status')==='pending_verification'&&(s(r,'recorded_by')!==staff.id||staff.roles.includes('super_admin'))&&<Form action={A.verifyServicePaymentAction} fixed={fixed(r)} label="Record verification decision" back={detail}><p>{s(r,'recorded_by')===staff.id?'Super Administrator self-verification: explicit justification required.':'Verify actual funds independently.'}</p><Field name="decision" label="Decision" options={opts(['verified','rejected'])} required/><Field name="notes" label="Verification justification" multiline required/></Form>}{can('services.payments.allocate')&&s(r,'verification_status')==='verified'&&s(r,'transaction_type')==='payment'&&Number(r.available_amount)>0&&quotationOptions.length>0&&<Form action={A.allocateServicePaymentAction} fixed={{id}} submission label="Allocate payment" back={detail}><Field name="quotation_id" label="Accepted quotation" options={quotationOptions} required/><Field name="amount" label="Amount (NGN)" required/><Field name="notes" label="Allocation notes" multiline/></Form>}<h2 className="font-semibold">Allocation history</h2>{allocations.map(x=><Data key={s(x,'id')} row={x} fields={['quotation_reference','allocation_type','allocated_amount','created_at']}/>)}{can('services.payments.reverse')&&s(r,'verification_status')==='verified'&&s(r,'transaction_type')==='payment'&&allocations.length<100&&<Form action={A.reverseServicePaymentAction} fixed={fixed(r)} submission reversals label="Reverse payment" back={detail}><Field name="amount" label="Total reversal amount (NGN)" required/><Field name="date" label="Reversal date" type="date" required/><Field name="reason" label="Reversal reason" multiline required/>{allocations.filter(x=>s(x,'allocation_type')==='allocation').map(x=><div key={s(x,'id')}><input type="hidden" name="allocation_id" value={s(x,'id')}/><Field name="allocation_amount" label={`Reverse allocation ${s(x,'quotation_reference')} (${money(x.allocated_amount)})`} value="0" required/></div>)}</Form>}<h2 className="font-semibold">Accepted quotations (same customer)</h2>{customerSummaries.map(q=><Data key={s(q,'id')} row={q} fields={['quotation_reference','id','outstanding_balance','initial_payment_shortfall']}/>)}</>}
 </main>;
}
