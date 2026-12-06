"use client";
import { useActionState, useState, type ReactNode } from "react";
import { toWatInput, fromWatInput } from "@/lib/admin/date-time";
import type { AcademyActionState } from "@/app/admin/(protected)/academy/actions";
export type Action = (state: AcademyActionState, data: FormData) => Promise<AcademyActionState>;
export function ManagementForm({action, children, label}: {action: Action; children: ReactNode; label: string}) {
 const [state, submit, pending] = useActionState(action, {});
 return <form action={submit} className="space-y-4 rounded-xl border border-slate-200 bg-white p-5">
 <fieldset disabled={pending || !!state.success} className="space-y-4">{children}<button type="submit" className="rounded-lg bg-primary px-4 py-2 text-white disabled:opacity-50">{pending ? "Saving…" : label}</button></fieldset>
 {state.error && <p role="alert" className="text-red-700">{state.field ? `${state.field}: ` : ""}{state.error}</p>}
 {state.success && <p role="status" className="text-green-700">{state.success} <a className="underline" href={"?"}>Return to directory</a></p>}
 </form>;
}
export function Field({name,label,value="",required=false,type="text",multiline=false,options}: {name:string;label:string;value?:string|number|null;required?:boolean;type?:string;multiline?:boolean;options?:{value:string;label:string}[]}) {
 const [current,setCurrent]=useState(String(value??""));
 const original=String(value??"");
 const [local,setLocal]=useState(()=>toWatInput(original));
 const cls="block w-full rounded-lg border border-slate-300 bg-white px-3 py-2 text-slate-900";
 if(type==="datetime-local") return <label className="block space-y-1 text-sm font-medium"><span>{label} (WAT)</span><input className={cls} type="datetime-local" value={local} onChange={e=>setLocal(e.target.value)} required={required}/><input type="hidden" name={name} value={fromWatInput(local,original)}/><span className="block text-xs text-slate-500">Nigeria time (UTC+1)</span></label>;
 return <label className="block space-y-1 text-sm font-medium"><span>{label}</span>{options ? <select className={cls} name={name} value={current} onChange={e=>setCurrent(e.target.value)} required={required}><option value="">Select…</option>{options.map(o=><option key={o.value} value={o.value}>{o.label}</option>)}</select> : multiline ? <textarea className={cls} name={name} value={current} onChange={e=>setCurrent(e.target.value)} required={required} rows={4}/> : <input className={cls} name={name} type={type} value={current} onChange={e=>setCurrent(e.target.value)} required={required} />}</label>;
}
