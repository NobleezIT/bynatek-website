"use server";

import { redirect } from "next/navigation";
import { revalidatePath } from "next/cache";
import { requirePermission } from "@/lib/auth/server";
import { createClient } from "@/lib/supabase/server";
import { validateCertificate, validCertificateDate } from "@/lib/academy/certificates";
import { parseCertificateRegister } from "@/lib/academy/certificate-register";

const path = "/admin/academy/certificates";
const field = (form: FormData, key: string) => String(form.get(key) ?? "").trim();

async function registerRows(rows: ReturnType<typeof parseCertificateRegister>) {
  const client = await createClient();
  const { error, data } = await client.rpc("import_academy_certificates", { p_rows: rows });
  if (error) return error.code === "23505" ? "A certificate ID already has different details. No records were imported." : "The register could not be saved.";
  revalidatePath(path);
  return "Saved " + data + " new pending certificate(s). Matching records were kept.";
}

export async function importRegister(form: FormData) {
  await requirePermission("academy.certificates.manage");
  const file = form.get("register");
  let message: string;
  if (!(file instanceof File) || file.size < 1 || file.size > 250_000) message = "Choose a CSV under 250 KB.";
  else {
    try { message = await registerRows(parseCertificateRegister(await file.text())); }
    catch (error) { message = error instanceof Error ? error.message : "Invalid register."; }
  }
  redirect(path + "?message=" + encodeURIComponent(message));
}

export async function addCertificate(form: FormData) {
  await requirePermission("academy.certificates.manage");
  let message: string;
  try {
    message = await registerRows([validateCertificate({
      certificate_id: field(form, "certificate_id"), recipient_name: field(form, "recipient_name"),
      programme: field(form, "programme"), register_date: field(form, "register_date"),
    })]);
  } catch (error) { message = error instanceof Error ? error.message : "Invalid details."; }
  redirect(path + "?message=" + encodeURIComponent(message));
}

export async function changeCertificate(form: FormData) {
  await requirePermission("academy.certificates.manage");
  const action = field(form, "operation");
  const date = field(form, "issue_date");
  if (action === "issue" && (!validCertificateDate(date) || field(form, "confirmed") !== "on")) redirect(path + "?message=Enter+a+valid+issue+date.");
  const client = await createClient();
  const { error } = await client.rpc("manage_academy_certificate", {
    p_certificate_id: field(form, "certificate_id"), p_action: action,
    p_recipient_name: field(form, "recipient_name") || null,
    p_programme: field(form, "programme") || null,
    p_issue_date: action === "issue" ? date : null,
    p_reason: field(form, "reason") || null,
  });
  revalidatePath(path);
  redirect(path + "?message=" + encodeURIComponent(error ? "The operation failed. Check the details and current certificate status." : "Certificate updated."));
}

export async function issueCertificates(form: FormData) {
  await requirePermission("academy.certificates.manage");
  const date = field(form, "issue_date");
  const selected = form.getAll("selected_certificate");
  let message: string;
  if (!validCertificateDate(date) || field(form, "confirmed") !== "on" || selected.length < 1 || selected.length > 50) {
    message = "Select the certificates, enter the issue date and confirm the awards.";
  } else {
    try {
      const rows = selected.map(value => {
        if (typeof value !== "string" || value.length > 1500) throw new Error("Invalid selection.");
        return validateCertificate(JSON.parse(value));
      });
      const client = await createClient();
      const { data, error } = await client.rpc("issue_academy_certificates", { p_rows: rows, p_issue_date: date });
      message = error ? "Bulk issuance failed. Refresh and review the selected pending certificates. No changes were made by this request." : `Issued ${data} certificate(s).`;
    } catch {
      message = "Invalid certificate selection. Refresh and try again.";
    }
  }
  revalidatePath(path);
  redirect(path + "?message=" + encodeURIComponent(message));
}
