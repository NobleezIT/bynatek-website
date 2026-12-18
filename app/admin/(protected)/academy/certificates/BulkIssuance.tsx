"use client";

import { useState } from "react";
import { useFormStatus } from "react-dom";
import type { CertificateRecord } from "@/lib/academy/certificates";
import { issueCertificates } from "./actions";

function IssueButton({ count, confirmed }: { count: number; confirmed: boolean }) {
  const { pending } = useFormStatus();
  return <button disabled={!count || !confirmed || pending} className="rounded-lg bg-primary px-4 py-2 font-semibold text-white disabled:opacity-50">
    {pending ? "Issuing…" : `Issue ${count} selected certificate${count === 1 ? "" : "s"}`}
  </button>;
}

export default function BulkIssuance({ records }: { records: CertificateRecord[] }) {
  const [selected, setSelected] = useState<string[]>([]);
  const [confirmed, setConfirmed] = useState(false);
  const selectedCount = records.filter(record => selected.includes(record.certificate_id)).length;
  const allSelected = selectedCount === records.length;

  function select(ids: string[]) {
    setSelected(ids);
    setConfirmed(false);
  }

  if (!records.length) return null;
  return <form action={issueCertificates} className="space-y-4 rounded-xl border border-border bg-white p-5">
    <h3 className="text-xl font-bold text-primary">Bulk issue certificates</h3>
    <p className="text-sm text-muted">Select pending awards from this page, review the recipients and use one actual issue date for all selected certificates.</p>
    <div className="flex flex-wrap items-center justify-between gap-2">
      <label className="flex items-center gap-2 font-semibold"><input type="checkbox" checked={allSelected} onChange={event => select(event.target.checked ? records.map(record => record.certificate_id) : [])} /> Select all pending on this page</label>
      <span role="status" className="text-sm">{selectedCount} of {records.length} selected</span>
    </div>
    <div className="max-h-96 space-y-2 overflow-y-auto rounded-lg border border-border p-3">
      {records.map(record => <label key={record.certificate_id} className="flex cursor-pointer items-start gap-3 rounded-md border border-border p-3">
        <input className="mt-1" type="checkbox" name="selected_certificate" value={JSON.stringify({ certificate_id: record.certificate_id, recipient_name: record.recipient_name, programme: record.programme, register_date: record.register_date })} checked={selected.includes(record.certificate_id)} onChange={event => select(event.target.checked ? [...selected, record.certificate_id] : selected.filter(id => id !== record.certificate_id))} />
        <span><strong className="block">{record.recipient_name}</strong><span className="block text-sm text-muted">{record.certificate_id} · {record.programme}</span></span>
      </label>)}
    </div>
    <label className="block">Actual date of issue<input name="issue_date" type="date" required onChange={() => setConfirmed(false)} className="mt-1 block rounded-lg border border-border bg-white px-3 py-2" /></label>
    <label className="flex items-start gap-2"><input type="checkbox" name="confirmed" checked={confirmed} required onChange={event => setConfirmed(event.target.checked)} className="mt-1" /> I confirm all selected certificates were awarded by Bynatek Digital Limited on this date.</label>
    <IssueButton count={selectedCount} confirmed={confirmed} />
  </form>;
}
