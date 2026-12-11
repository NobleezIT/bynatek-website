"use client";

import Link from "next/link";
import Script from "next/script";
import { useEffect, useRef, useState, type FormEvent } from "react";
import {
  PUBLIC_SERVICE_ACTION, SERVICE_PROMPTS, type PublicService, type PublicServiceDepartment,
} from "@/lib/services/public-types";

type Turnstile = {
  render: (element: HTMLElement, options: Record<string, unknown>) => string;
  reset: (id: string) => void;
  remove: (id: string) => void;
};
const api = () => (window as Window & { turnstile?: Turnstile }).turnstile;
const control = "mt-1 block w-full rounded-lg border border-border bg-white px-3 py-2.5 text-sm focus:outline-2 focus:outline-secondary";

export function PublicServiceRequestForm({ services, department, initialSlug }: {
  services: PublicService[];
  department: PublicServiceDepartment;
  initialSlug?: string;
}) {
  const [slug, setSlug] = useState(initialSlug ?? "");
  const [customerType, setCustomerType] = useState("individual");
  const [delivery, setDelivery] = useState("");
  const [ready, setReady] = useState(false);
  const [token, setToken] = useState("");
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState("");
  const [success, setSuccess] = useState(false);
  const mount = useRef<HTMLDivElement>(null);
  const widget = useRef<string | null>(null);
  const submission = useRef<string | null>(null);
  const submitting = useRef(false);
  const sitekey = process.env.NEXT_PUBLIC_TURNSTILE_SITE_KEY;
  const service = services.find(item => item.slug === slug);

  useEffect(() => {
    const turnstile = api();
    if (!ready || !turnstile || !mount.current || !sitekey) return;
    widget.current = turnstile.render(mount.current, {
      sitekey,
      action: PUBLIC_SERVICE_ACTION,
      callback: (value: string) => setToken(value),
      "expired-callback": () => setToken(""),
      "error-callback": () => {
        setToken("");
        setMessage("The security check could not load. Try again or contact us.");
      },
    });
    return () => {
      if (widget.current) turnstile.remove(widget.current);
      widget.current = null;
    };
  }, [ready, sitekey]);

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (submitting.current || !service || !token || success) return;
    const values = Object.fromEntries(new FormData(event.currentTarget));
    submission.current ??= crypto.randomUUID();
    submitting.current = true;
    setBusy(true);
    setMessage("");
    try {
      const response = await fetch("/api/services/request", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          ...values, department, service_id: service.id, form_template: service.form_template,
          form_version: service.form_version, privacy_acknowledged: values.privacy_acknowledged === "on",
          submission_id: submission.current, token,
        }),
      });
      const result = await response.json();
      setMessage(result.message);
      if (response.ok) setSuccess(true);
    } catch {
      setMessage("Unable to submit your request right now. Try again.");
    } finally {
      submitting.current = false;
      setBusy(false);
      setToken("");
      if (widget.current) api()?.reset(widget.current);
    }
  }

  return (
    <div className="rounded-2xl border border-border bg-white p-6 shadow-sm sm:p-8">
      <Script src="https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit" strategy="afterInteractive"
        onReady={() => setReady(true)} onError={() => setMessage("The security check could not load. Try again or contact us.")} />
      <form onSubmit={submit} aria-busy={busy} className="space-y-4">
        <fieldset disabled={busy || success} className="space-y-4">
          <label className="block text-sm font-medium">Service
            <select className={control} value={slug} onChange={event => {
              setSlug(event.target.value);
              setDelivery("");
            }} required>
              <option value="">Select a service</option>
              {services.map(item => <option key={item.id} value={item.slug}>{item.title}</option>)}
            </select>
          </label>
          {service && (
            <div key={service.id} className="space-y-4">
              <label className="block text-sm font-medium">{SERVICE_PROMPTS[service.form_template]}
                <textarea name="focus" className={control} maxLength={500} rows={2} required />
              </label>
              <label className="block text-sm font-medium">Request summary
                <textarea name="description" className={control} maxLength={5000} rows={4} required />
              </label>
              <label className="block text-sm font-medium">Delivery preference
                <select name="delivery_mode" className={control} value={delivery}
                  onChange={event => setDelivery(event.target.value)} required>
                  <option value="">Select delivery</option>
                  {service.delivery_modes.map(mode => (
                    <option key={mode} value={mode}>{mode === "remote" ? "Remote" : "Onsite"}</option>
                  ))}
                  {service.delivery_modes.length === 2 && <option value="either">Either</option>}
                </select>
              </label>
              {delivery === "onsite" && <div className="grid gap-3 sm:grid-cols-2">
                <label className="block text-sm font-medium">State
                  <input name="state" className={control} maxLength={100} required />
                </label>
                <label className="block text-sm font-medium">City
                  <input name="city" className={control} maxLength={100} required />
                </label>
              </div>}
            </div>
          )}
          <div className="grid gap-3 sm:grid-cols-2">
            <label className="block text-sm font-medium">Requesting as
              <select name="customer_type" className={control} value={customerType}
                onChange={event => setCustomerType(event.target.value)}>
                <option value="individual">Individual</option>
                <option value="organisation">Organisation</option>
              </select>
            </label>
            <label className="block text-sm font-medium">Full name
              <input name="full_name" autoComplete="name" className={control} maxLength={150} required />
            </label>
            {customerType === "organisation" && <label className="block text-sm font-medium sm:col-span-2">Organisation name
              <input name="organisation_name" autoComplete="organization" className={control} maxLength={200} required />
            </label>}
            <label className="block text-sm font-medium">Email address
              <input name="email" type="email" autoComplete="email" className={control} maxLength={254} />
            </label>
            <label className="block text-sm font-medium">Phone number
              <input name="phone" type="tel" autoComplete="tel" className={control} maxLength={64} />
            </label>
          </div>
          <p className="text-sm text-muted">Enter an email address or phone number. Keep passwords and payment details out of the request.</p>
          <div hidden><input name="website" tabIndex={-1} autoComplete="off" /></div>
          <label className="flex items-start gap-2 text-sm">
            <input type="checkbox" name="privacy_acknowledged" required className="mt-1" />
            <span>I have read the <Link href="/privacy-policy" className="text-primary underline">Privacy Policy</Link> and acknowledge that my details will be used to respond to this request.</span>
          </label>
        </fieldset>
        <div hidden={success} ref={mount} />
        {!sitekey && <p className="text-sm text-muted">Online requests are temporarily unavailable.</p>}
        {!success && <button disabled={busy || !token || !service} className="rounded-lg bg-primary px-5 py-3 font-semibold text-white hover:bg-navy disabled:opacity-50">
          {busy ? "Sending…" : "Send request"}
        </button>}
        {message && <p role={success ? "status" : "alert"} className={success ? "text-sm text-green-700" : "text-sm text-red-700"}>{message}</p>}
      </form>
    </div>
  );
}
