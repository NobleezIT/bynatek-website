"use client";

import { useEffect, useRef, useState, type FormEvent } from "react";
import Script from "next/script";
import { CERTIFICATE_ISSUER, type VerifiedCertificate } from "@/lib/academy/certificates";

type Turnstile = { render: (element: HTMLElement, options: Record<string, unknown>) => string; reset: (id: string) => void; remove: (id: string) => void };
const turnstileApi = () => (window as Window & { turnstile?: Turnstile }).turnstile;
const field = "mt-1 w-full rounded-lg border border-border bg-white px-3 py-2.5";

export default function CertificateVerificationForm() {
  const mount = useRef<HTMLDivElement>(null);
  const widget = useRef<string | null>(null);
  const [ready, setReady] = useState(false);
  const [token, setToken] = useState("");
  const [busy, setBusy] = useState(false);
  const [securityError, setSecurityError] = useState(false);
  const [message, setMessage] = useState("");
  const [certificate, setCertificate] = useState<VerifiedCertificate | null>(null);
  const sitekey = process.env.NEXT_PUBLIC_TURNSTILE_SITE_KEY;

  useEffect(() => {
    const api = turnstileApi();
    if (!ready || !api || !mount.current || !sitekey) return;
    const fail = () => { setToken(""); setSecurityError(true); };
    widget.current = api.render(mount.current, {
      sitekey, action: "certificate_verification",
      callback: (value: string) => { setToken(value); setSecurityError(false); },
      "error-callback": fail, "expired-callback": fail, "timeout-callback": fail,
    });
    return () => { if (widget.current) api.remove(widget.current); widget.current = null; };
  }, [ready, sitekey]);

  function reset() {
    setToken("");
    setSecurityError(false);
    const api = turnstileApi();
    if (api && widget.current) api.reset(widget.current);
  }

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!token || busy) return;
    setBusy(true);
    setMessage("");
    setCertificate(null);
    const data = Object.fromEntries(new FormData(event.currentTarget));
    try {
      const response = await fetch("/api/certificates/verify", {
        method: "POST", headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ ...data, token }),
      });
      const result = await response.json();
      if (response.ok && result.certificate) setCertificate(result.certificate);
      else setMessage(result.message || "Verification unavailable.");
    } catch {
      setMessage("Verification temporarily unavailable. Please try again.");
    } finally { setBusy(false); reset(); }
  }

  return <div className="brand-card">
    <Script src="https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit" strategy="afterInteractive" onReady={() => setReady(true)} onError={() => setSecurityError(true)} />
    <form onSubmit={submit} className="space-y-5">
      <label className="block font-semibold">Certificate ID<input name="certificate_id" required maxLength={80} autoComplete="off" placeholder="BDL-COURSE-2026-001" className={field} onChange={() => { setCertificate(null); setMessage(""); }} /></label>
      <label className="block font-semibold">Recipient name<input name="recipient_name" required maxLength={150} autoComplete="off" className={field} onChange={() => { setCertificate(null); setMessage(""); }} /></label>
      <div ref={mount} />
      {!sitekey && <p role="status">Verification is temporarily unavailable.</p>}
      {securityError && <button type="button" className="text-primary underline" onClick={reset}>Retry security check</button>}
      <button className="brand-action brand-action-primary w-full disabled:opacity-50" disabled={busy || !token}>{busy ? "Checking…" : "Verify certificate"}</button>
    </form>
    {message && <p role="status" className="mt-5 rounded-lg bg-slate-100 p-4">{message}</p>}
    {certificate && <section role="status" className="mt-6 rounded-xl border border-green-300 bg-green-50 p-5">
      <h2 className="text-xl font-bold text-green-900">Certificate verified</h2>
      <dl className="mt-4 space-y-2">
        <dt className="font-semibold">Certificate ID</dt><dd>{certificate.certificate_id}</dd>
        <dt className="font-semibold">Recipient</dt><dd>{certificate.recipient_name}</dd>
        <dt className="font-semibold">Programme</dt><dd>{certificate.programme}</dd>
        <dt className="font-semibold">Date of issue</dt><dd>{new Intl.DateTimeFormat("en-GB", { day: "numeric", month: "long", year: "numeric", timeZone: "UTC" }).format(new Date(certificate.issue_date))}</dd>
        <dt className="font-semibold">Issuer</dt><dd>{CERTIFICATE_ISSUER}</dd>
      </dl>
    </section>}
  </div>;
}
