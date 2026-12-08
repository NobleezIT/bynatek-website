"use client";
import { useState, useEffect, useRef, type FormEvent } from "react";
import Script from "next/script";
import Link from "next/link";

const field = "mt-1 block w-full rounded-lg border border-border bg-white px-3 py-2 text-foreground";
type Turnstile = {render:(el:HTMLElement,options:Record<string,unknown>)=>string;reset:(id:string)=>void;remove:(id:string)=>void};
const api=()=> (window as Window & {turnstile?:Turnstile}).turnstile;
export default function RegistrationPreview({cohortId}:{cohortId:string}) {
 const mount=useRef<HTMLDivElement>(null),widget=useRef<string|null>(null),submission=useRef<string|null>(null),pending=useRef(false);
 const [ready,setReady]=useState(false),[token,setToken]=useState(""),[busy,setBusy]=useState(false),[message,setMessage]=useState(""),[success,setSuccess]=useState(false);
 const sitekey=process.env.NEXT_PUBLIC_TURNSTILE_SITE_KEY;
 useEffect(()=>{const t=api();if(!ready||!t||!mount.current||!sitekey)return;widget.current=t.render(mount.current,{sitekey,action:"academy_registration",callback:(v:string)=>setToken(v),"expired-callback":()=>setToken(""),"error-callback":()=>setToken("")});return()=>{if(widget.current)t.remove(widget.current);widget.current=null;};},[ready,sitekey]);
 async function submit(e:FormEvent<HTMLFormElement>){e.preventDefault();if(pending.current||!token||success)return;const form=e.currentTarget;const data=Object.fromEntries(new FormData(form));submission.current??=crypto.randomUUID();pending.current=true;setBusy(true);setMessage("");
 try{const res=await fetch("/api/academy/register",{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify({...data,cohort_id:cohortId,submission_id:submission.current,token,privacy_acknowledged:data.privacy_acknowledged==="on",guardian_consent:data.guardian_consent==="on",adult_confirmed:data.adult_confirmed==="on"})});const result=await res.json();setMessage(result.message);if(res.ok){setSuccess(true);form.reset();}}catch{setMessage("Unable to submit. Please try again.");}finally{pending.current=false;setBusy(false);setToken("");if(widget.current)api()?.reset(widget.current);}}

  const [guardian, setGuardian] = useState(false);
  return <section className="rounded-2xl border border-border bg-white p-6 shadow-sm">
    <h2 className="text-xl font-bold text-primary">Registration</h2>
    <p className="mt-3 rounded-lg bg-slate-100 p-3 text-sm text-muted">Development testing only. Use fictional information.</p>
    <Script src="https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit" strategy="afterInteractive" onReady={()=>setReady(true)} onError={()=>setMessage("Security check could not load.")}/><form onSubmit={submit} className="mt-5 space-y-4"><fieldset disabled={busy||success} className="space-y-4">
      <label className="block text-sm font-medium">Registration type<select name="registration_type" className={field} value={guardian ? "guardian_assisted" : "individual"} onChange={e => setGuardian(e.target.value === "guardian_assisted")}><option value="individual">For myself (18 or older)</option><option value="guardian_assisted">For a child (parent or guardian)</option></select></label>
      <label className="block text-sm font-medium">{guardian ? "Parent or guardian full name" : "Full name"}<input name="full_name" required className={field} maxLength={150} autoComplete="off" /></label>
      <label className="block text-sm font-medium">{guardian ? "Parent or guardian email" : "Email"}<input name="email" className={field} type="email" maxLength={254} autoComplete="off" /></label>
      <label className="block text-sm font-medium">{guardian ? "Parent or guardian phone" : "Phone"}<input name="phone" className={field} type="tel" maxLength={30} autoComplete="off" /></label>
      <p className="text-xs text-muted">At least one contact method is required for registration.</p>
      {guardian && <div className="space-y-4" key="guardian">
        <label className="block text-sm font-medium">Participant full name<input name="participant_name" required className={field} maxLength={150} autoComplete="off" /></label>
        <label className="block text-sm font-medium">Participant age group<select name="age_group" required className={field} defaultValue=""><option value="" disabled>Select age group</option><option value="under_13">Under 13</option><option value="13_to_17">13–17</option></select></label>
        <label className="block text-sm font-medium">Relationship to participant<input name="relationship" required className={field} maxLength={100} autoComplete="off" /></label>
        <label className="flex items-start gap-2 text-sm"><input name="guardian_consent" required type="checkbox" className="mt-1"/>I am authorised to register this child and consent to their participation. Read the <Link href="/safeguarding-policy" className="underline">safeguarding policy</Link>.</label>
      </div>}
      <label className="flex items-start gap-2 text-sm"><input name="privacy_acknowledged" required type="checkbox" className="mt-1"/> <span>I acknowledge the <Link href="/privacy-policy" className="underline">privacy notice</Link>.</span></label>
      <p className="text-sm text-muted">Registration is subject to review. No payment is collected here and submitting a registration does not reserve a seat.</p>
      {!guardian && <label className="flex items-start gap-2 text-sm"><input name="adult_confirmed" type="checkbox" required/>I confirm that I am 18 or older.</label>}
      <div hidden aria-hidden="true"><input name="website" tabIndex={-1} autoComplete="off"/></div></fieldset>
      <div ref={mount}/>{!sitekey&&<p>Online registration temporarily unavailable.</p>}
      <button disabled={busy||success||!token} className="w-full rounded-lg bg-primary px-4 py-3 font-semibold text-white disabled:opacity-50">{success?"Registration received":busy?"Submitting…":"Submit registration"}</button><p role="status">{message}</p>
      <p className="text-sm text-muted">Corporate training? <Link href="/contact" className="underline">Contact Bynatek</Link>.</p>
    </form>
  </section>;
}
