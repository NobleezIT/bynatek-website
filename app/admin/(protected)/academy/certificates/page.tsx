import Link from "next/link";
import { requirePermission } from "@/lib/auth/server";
import { createClient } from "@/lib/supabase/server";
import { CERTIFICATE_ISSUER, type CertificateRecord } from "@/lib/academy/certificates";
import { addCertificate, changeCertificate, importRegister } from "./actions";
import BulkIssuance from "./BulkIssuance";

const input = "mt-1 w-full rounded-lg border border-border bg-white px-3 py-2";
const button = "rounded-lg bg-primary px-4 py-2 font-semibold text-white";
const panel = "rounded-xl border border-border bg-white p-5";

export default async function Certificates({ searchParams }: { searchParams: Promise<{ q?: string; page?: string; message?: string }> }) {
  await requirePermission("academy.certificates.manage");
  const params = await searchParams;
  const search = typeof params.q === "string" ? params.q.slice(0, 150) : "";
  const page = Math.min(10000, Math.max(0, Number.isSafeInteger(Number(params.page)) ? Number(params.page) : 0));
  const client = await createClient();
  const { data, error } = await client.rpc("list_academy_certificates", { p_search: search, p_offset: page * 50 });
  if (error) throw new Error("Unable to load the certificate register.");
  if (!Array.isArray(data)) throw new Error("Invalid certificate register response.");
  const records: CertificateRecord[] = data;
  const pageLink = (value: number) => "?q=" + encodeURIComponent(search) + "&page=" + value;
  return <main className="mx-auto max-w-6xl space-y-6">
    <Link href="/admin/academy" className="font-semibold text-primary underline">Back to Academy</Link>
    <h1 className="text-3xl font-bold text-primary">Certificates</h1>
    <p className="text-muted">Issuer — {CERTIFICATE_ISSUER}. Import or register pending certificates, issue confirmed awards, and revoke invalid awards.</p>
    {typeof params.message === "string" && <p role="status" className="rounded-lg bg-sky-50 p-4">{params.message.slice(0, 500)}</p>}
    <div className="grid gap-5 lg:grid-cols-2">
      <form action={importRegister} className={panel + " space-y-4"}>
        <h2 className="text-xl font-bold text-primary">Import certificate register</h2>
        <p className="text-sm text-muted">Upload the Bynatek register CSV. Only pending entries are imported. Matching records are skipped and conflicting IDs reject the whole import.</p>
        <label className="block">Register CSV<input type="file" name="register" accept=".csv,text/csv" required className={input} /></label>
        <button className={button}>Import pending certificates</button>
      </form>
      <form action={addCertificate} className={panel + " space-y-3"}>
        <h2 className="text-xl font-bold text-primary">Register a certificate</h2>
        <label className="block">Certificate ID<input name="certificate_id" placeholder="BDL-COURSE-2026-001" required maxLength={80} className={input} /></label>
        <label className="block">Recipient name<input name="recipient_name" required maxLength={150} className={input} /></label>
        <label className="block">Programme<input name="programme" required maxLength={200} className={input} /></label>
        <label className="block">Register date<input name="register_date" type="date" required className={input} /></label>
        <button className={button}>Save pending record</button>
      </form>
    </div>
    <section className="space-y-3">
      <h2 className="text-xl font-bold text-primary">Certificate register</h2>
      <form className="flex flex-wrap items-end gap-2">
        <label className="flex-1">Search by ID, name or programme<input name="q" defaultValue={search} maxLength={150} className={input} /></label>
        <button className={button}>Search</button>
      </form>
      <BulkIssuance key={JSON.stringify(records.slice(0, 50).filter(record => record.status === "pending"))} records={records.slice(0, 50).filter(record => record.status === "pending")} />
      {!records.length && <p className={panel}>No certificates found.</p>}
      {records.slice(0, 50).map(record => <article key={record.certificate_id} className={panel}>
        <div className="flex flex-wrap items-center justify-between gap-2">
          <h3 className="font-bold text-primary">{record.certificate_id}</h3>
          <span className="rounded-full bg-slate-100 px-3 py-1 text-sm font-semibold capitalize">{record.status}</span>
        </div>
        <p className="mt-2 font-semibold">{record.recipient_name}</p><p>{record.programme}</p>
        <p className="text-sm text-muted">Register date {record.register_date}{record.issue_date && " · Issued " + record.issue_date}</p>
        {record.status === "pending" && <details className="mt-3 border-t border-border pt-3">
          <summary className="cursor-pointer font-semibold text-primary">Correct or issue</summary>
          <form action={changeCertificate} className="mt-3 space-y-2">
            <input type="hidden" name="certificate_id" value={record.certificate_id} />
            <label className="block">Recipient name<input name="recipient_name" defaultValue={record.recipient_name} maxLength={150} required className={input} /></label>
            <label className="block">Programme<input name="programme" defaultValue={record.programme} maxLength={200} required className={input} /></label>
            <button name="operation" value="correct" className={button}>Save corrections</button>
          </form>
          <form action={changeCertificate} className="mt-4 space-y-2">
            <input type="hidden" name="certificate_id" value={record.certificate_id} />
            <label className="block">Actual date of issue<input type="date" name="issue_date" required className={input} /></label>
            <label className="flex items-center gap-2"><input type="checkbox" name="confirmed" required /> I confirm the certificate was awarded by Bynatek Digital Limited.</label>
            <button name="operation" value="issue" className={button}>Issue certificate</button>
          </form>
        </details>}
        {record.status !== "revoked" && <details className="mt-3"><summary className="cursor-pointer font-semibold text-red-700">Revoke this certificate</summary>
          <form action={changeCertificate} className="mt-3 space-y-2">
            <input type="hidden" name="certificate_id" value={record.certificate_id} />
            <label className="block">Reason for revocation<textarea name="reason" required maxLength={500} className={input} /></label>
            <button name="operation" value="revoke" className="rounded-lg bg-red-800 px-4 py-2 text-white">Revoke permanently</button>
          </form>
        </details>}
      </article>)}
      <nav aria-label="Certificate pages" className="flex gap-4">
        {page > 0 && <Link className="underline" href={pageLink(page-1)}>Previous</Link>}
        {records.length > 50 && <Link className="underline" href={pageLink(page+1)}>Next</Link>}
      </nav>
    </section>
  </main>;
}
