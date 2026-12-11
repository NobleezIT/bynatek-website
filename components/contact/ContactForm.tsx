"use client";
import { useEffect, useRef, useState, type FormEvent } from "react";
import Script from "next/script";
import Link from "next/link";
import type { PreIntakeCourse } from "@/lib/academy/pre-intake";
import { ENQUIRY_CATEGORIES } from "@/lib/enquiries/constants";
type Turnstile = {render: (el:HTMLElement, options:Record<string,unknown>)=>string; reset:(id:string)=>void; remove:(id:string)=>void};
const api=()=> (window as Window & {turnstile?:Turnstile}).turnstile;
const field="mt-1 w-full rounded-lg border border-border bg-white px-3 py-2.5 text-sm focus:outline-2 focus:outline-secondary";
export default function ContactForm({ application }: { application?: PreIntakeCourse } = {}){
 const mount=useRef<HTMLDivElement>(null), widget=useRef<string|null>(null), submission=useRef<string|null>(null);
 const [ready,setReady]=useState(false),[token,setToken]=useState(""),[busy,setBusy]=useState(false),[message,setMessage]=useState(""),[success,setSuccess]=useState(false);
 const sitekey = process.env.NEXT_PUBLIC_TURNSTILE_SITE_KEY;
 const [securityStatus, setSecurityStatus] = useState<"waiting" | "verified" | "failed" | "expired">("waiting");

 useEffect(() => {
   const turnstile = api();
   if (!ready || !turnstile || !mount.current || !sitekey) return;
   const restart = (status: "failed" | "expired") => {
     setToken("");
     setSecurityStatus(status);
   };
   widget.current = turnstile.render(mount.current, {
     sitekey,
     action: "contact_enquiry",
     callback: (value: string) => {
       setToken(value);
       setSecurityStatus("verified");
     },
     "error-callback": () => restart("failed"),
     "expired-callback": () => restart("expired"),
     "timeout-callback": () => restart("expired"),
   });
   return () => {
     if (widget.current) turnstile.remove(widget.current);
     widget.current = null;
   };
 }, [ready, sitekey]);

 useEffect(() => {
   if (!sitekey || securityStatus !== "waiting") return;
   const timer = window.setTimeout(() => setSecurityStatus("failed"), 20_000);
   return () => window.clearTimeout(timer);
 }, [securityStatus, sitekey]);

 function resetSecurityCheck() {
   const turnstile = api();
   if (!widget.current || !turnstile) return;
   setToken("");
   setSecurityStatus("waiting");
   turnstile.reset(widget.current);
 }
 async function submit(e:FormEvent<HTMLFormElement>){e.preventDefault();if(busy||!token||(application&&success))return;const form=e.currentTarget;const data=Object.fromEntries(new FormData(form));submission.current??=crypto.randomUUID();setBusy(true);setMessage("");setSuccess(false);
 try{const res=await fetch("/api/contact",{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify({...data,...(application ? { kind: "academy_application", course: application.slug } : {}),privacy_acknowledged:data.privacy_acknowledged==="on",submission_id:submission.current,token})});const result=await res.json();setMessage(result.message);if(res.ok){setSuccess(true);form.reset();submission.current=null;}}catch{setMessage("Unable to submit. Please try again.");}finally{setBusy(false);resetSecurityCheck();}}
 return <div className="brand-card sm:p-8"><h2 className="text-2xl font-bold text-primary">{application ? "Course application" : "Send Us a Message"}</h2><p className="mt-3 text-sm text-muted">{application ? "Choose your preferred format and leave your WhatsApp number. Applying does not reserve a seat or require payment." : "Tell us how we can assist you. Provide an email address or phone number."}</p><Script src="https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit" strategy="afterInteractive" onReady={()=>setReady(true)} onError={() => setSecurityStatus("failed")}/><form onSubmit={submit} className="mt-6 space-y-4"><fieldset disabled={busy || Boolean(application && success)} className="space-y-4"><label className="block text-sm font-medium">Full name *<input name="full_name" autoComplete="name" required maxLength={150} className={field}/></label><label className="block text-sm font-medium">Email address<input name="email" type="email" autoComplete="email" maxLength={254} className={field}/></label><label className="block text-sm font-medium">{application ? "WhatsApp number" : "Phone number"}<input name="phone" type="tel" autoComplete="tel" maxLength={64} required={Boolean(application)} className={field}/></label>{application ? (
      <label className="block text-sm font-medium">
        Preferred format
        <select name="format" required defaultValue="" className={field}>
          <option value="" disabled>Select a format</option>
          {application.formats.map(format => <option key={format}>{format}</option>)}
        </select>
      </label>
    ) : <><label className="block text-sm font-medium">Enquiry category *<select name="category" required defaultValue="" className={field}><option value="" disabled>Select category</option>{ENQUIRY_CATEGORIES.map(c=><option key={c} value={c}>{c==="cac_registration"?"CAC Registration":c==="it_solutions"?"IT Solutions":c.replace(/_/g," ").replace(/\b\w/g,x=>x.toUpperCase())}</option>)}</select></label><label className="block text-sm font-medium">Subject *<input name="subject" required maxLength={150} className={field}/></label><label className="block text-sm font-medium">Message *<textarea name="message" required maxLength={3000} rows={5} className={field}/></label></>}<div hidden aria-hidden="true"><input name="website" tabIndex={-1} autoComplete="off"/></div><label className="flex items-start gap-2 text-sm"><input type="checkbox" name="privacy_acknowledged" required className="mt-1 size-4 shrink-0 accent-primary"/><span>I have read the <Link href="/privacy-policy" className="underline text-primary">Privacy Policy</Link> and acknowledge that my information will be used to respond to this {application ? "application" : "enquiry"}. For learners under 18, a parent or guardian must submit the enquiry.</span></label></fieldset><div ref={mount}/>
    {!(application && success) && !busy && (
      <div className="text-sm text-muted">
        <p role="status">
          {!sitekey ? "The online form is temporarily unavailable."
            : securityStatus === "failed" ? (ready ? "We couldn’t complete the security check. Please try again." : "The security check didn’t load. Refresh this page to try again.")
            : securityStatus === "expired" ? "The security check expired. Please try it again."
            : securityStatus === "waiting" ? "Waiting for the security check before you can submit."
            : null}
        </p>
        {ready && (securityStatus === "failed" || securityStatus === "expired") && (
          <button type="button" onClick={resetSecurityCheck} className="mt-2 font-semibold text-secondary underline">
            Try again
          </button>
        )}
      </div>
    )}<button disabled={busy||!token||Boolean(application&&success)} className="brand-action brand-action-primary w-full disabled:cursor-not-allowed disabled:opacity-50">{busy?"Sending…":application?(success?"Application received":"Submit application"):"Send enquiry"}</button><p role="status" className={success?"text-sm text-green-700":"text-sm text-slate-700"}>{message}</p></form></div>;
}
