"use client";

import { useEffect, useRef, useState, type FormEvent } from "react";

export function PaymentProofUpload() {
  const [token, setToken] = useState("");
  const [ready, setReady] = useState(false);
  const [busy, setBusy] = useState(false);
  const [success, setSuccess] = useState(false);
  const [message, setMessage] = useState("");
  const started = useRef(false);
  const inFlight = useRef(false);

  useEffect(() => {
    if (started.current) return;
    started.current = true;
    const value = window.location.hash.slice(1);
    if (/^[A-Za-z0-9_-]{43}$/.test(value)) {
      setToken(value);
      window.history.replaceState(window.history.state, "", window.location.pathname);
    }
    setReady(true);
  }, []);

  async function upload(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (inFlight.current || !token || success) return;
    const file = new FormData(event.currentTarget).get("proof");
    if (!(file instanceof File) || !file.size || file.size > 1048576 || !["image/png", "image/jpeg"].includes(file.type)) {
      setMessage("Choose a PNG or JPEG image no larger than 1 MB.");
      return;
    }
    inFlight.current = true;
    setBusy(true);
    setMessage("");
    try {
      const response = await fetch("/api/services/payment-proof", {
        method: "POST", headers: { "Content-Type": file.type, "X-Bynatek-Proof-Token": token },
        body: file, referrerPolicy: "no-referrer",
      });
      const result = await response.json();
      setMessage(result.message);
      if (response.ok) setSuccess(true);
    } catch {
      setMessage("Unable to upload your proof right now. Try again.");
    } finally {
      inFlight.current = false;
      setBusy(false);
    }
  }

  if (!ready) return <p role="status">Opening upload link…</p>;
  if (!token) return <p role="alert">Open the private upload link provided by Bynatek.</p>;

  return (
    <form onSubmit={upload} aria-busy={busy} className="space-y-4 rounded-2xl border border-border bg-white p-6">
      <fieldset disabled={busy || success} className="space-y-4">
        <label className="block text-sm font-medium">Payment proof image
          <input name="proof" type="file" accept="image/png,image/jpeg" required className="mt-2 block w-full text-sm" />
        </label>
        <p className="text-sm text-muted">Use a PNG or JPEG up to 1 MB. Include only the receipt information that identifies the payment.</p>
        <button className="rounded-lg bg-primary px-4 py-2 text-white disabled:opacity-50" type="submit">
          {busy ? "Uploading…" : "Upload proof"}
        </button>
      </fieldset>
      {message && <p role={success ? "status" : "alert"} className={success ? "text-green-700" : "text-red-700"}>{message}</p>}
    </form>
  );
}
