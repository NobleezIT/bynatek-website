"use client";
import { useActionState } from "react";
import { saveCustomer } from "@/app/admin/(protected)/customers/actions";
import type { FullCustomer } from "@/lib/customers/types";
import { CUSTOMER_TYPES,CUSTOMER_SOURCES,DUPLICATE_REVIEW_REASONS } from "@/lib/customers/constants";
const control="w-full rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm";
const label=(s:string)=>s.replace(/_/g," ");
export default function CustomerForm({customer}:{customer?:FullCustomer}) {
 const [state,action,pending]=useActionState(saveCustomer,{});
 const v=state.values ?? customer ?? {};
 const value=(k:string)=>String((v as Record<string,unknown>)[k]??"");
 const fields=[ ["full_name","Full name / primary contact",150,true],["organisation_name","Organisation name (organisations only)",200,false],["email","Email",254,false],["phone","Phone",64,false],["state","State",100,false],["city","City",100,false]] as const;
 return <form action={action} className="space-y-5 rounded-xl border border-slate-200 bg-white p-6 shadow-sm">
 {customer&&<><input type="hidden" name="customer_id" value={customer.id}/><input type="hidden" name="expected_updated_at" value={customer.updated_at}/></>}
 {state.error&&<p role="alert" className="rounded bg-red-50 p-3 text-red-800">{state.error}</p>}
 <div key={state.review?.review_token ?? "edit"} className="grid gap-4 sm:grid-cols-2">
 <label className="space-y-1 text-sm">Customer type<select name="customer_type" className={control} defaultValue={value("customer_type")||"individual"}>{CUSTOMER_TYPES.map(t=><option key={t}>{t}</option>)}</select></label>
 {!customer&&<label className="space-y-1 text-sm">Source<select name="source" className={control} defaultValue={value("source")||"manual"}>{CUSTOMER_SOURCES.map(t=><option key={t} value={t}>{label(t)}</option>)}</select></label>}
 {fields.map(([k,l,max,required])=><label key={k} className="space-y-1 text-sm">{l}<input name={k} defaultValue={value(k)} maxLength={max} required={required} type={k==="email"?"email":k==="phone"?"tel":"text"} className={control}/></label>)}
 </div><p className="text-sm text-slate-500">Provide at least one contact method. Review again after changing any identity fields.</p>
 {state.review&&<section className="space-y-3 rounded-lg border border-slate-200 p-4"><h2 className="font-semibold text-primary">Duplicate review — {state.review.match_count} potential matches</h2>{state.review.candidates.map(c=><div key={c.customer_id} className="border-b border-slate-200 pb-2 text-sm"><a className="font-medium underline" href={`/admin/customers/${c.customer_id}`} target="_blank" rel="noreferrer">{c.customer_reference}</a> · {c.full_name} · {c.organisation_name} · {c.email} · {c.phone} · {label(c.match_strength)}</div>)}<input type="hidden" name="duplicate_review_token" value={state.review.review_token}/>{state.review.match_count>0&&<label className="block text-sm">Reason for retaining a separate record<select name="duplicate_review_reason" className={control}><option value="">Select after verifying</option>{DUPLICATE_REVIEW_REASONS.map(r=><option key={r} value={r}>{label(r)}</option>)}</select></label>}</section>}
 <div className="flex flex-wrap gap-3"><button disabled={pending} name="intent" value="review" className="rounded-lg border border-primary px-4 py-2 text-primary">Review duplicates</button>{state.review&&<button disabled={pending} name="intent" value="save" className="rounded-lg bg-primary px-4 py-2 text-white">{pending?"Working…":"Save customer"}</button>}</div>
 </form>;
}
