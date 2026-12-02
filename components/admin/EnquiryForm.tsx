"use client";
import { useActionState } from "react";
import { saveEnquiry } from "@/app/admin/(protected)/customers/enquiries/actions";
export default function EnquiryForm({children,operation,id,updated,label}:{children?:React.ReactNode;operation:string;id?:string;updated?:string;label:string}) {
 const [state,action,pending]=useActionState(saveEnquiry,{});
 return <form action={action} className="space-y-4 rounded-xl border border-slate-200 bg-white p-5 shadow-sm"><input type="hidden" name="operation" value={operation}/>{id&&<input type="hidden" name="enquiry_id" value={id}/>} {updated&&<input type="hidden" name="expected_updated_at" value={updated}/>} {children}{state.error&&<p role="alert" className="text-sm text-red-700">{state.error}</p>}<button disabled={pending} className="rounded-lg bg-primary px-4 py-2 text-white disabled:opacity-50">{pending?"Saving…":label}</button></form>;
}
