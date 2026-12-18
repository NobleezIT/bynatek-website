export const CERTIFICATE_ISSUER = "Bynatek Digital Limited";
export const certificateIdPattern = /^BDL-[A-Z0-9]+(-[A-Z0-9]+)+$/;

export type CertificateInput = {
  certificate_id: string;
  recipient_name: string;
  programme: string;
  register_date: string;
};

export type CertificateRecord = CertificateInput & {
  issue_date: string | null;
  status: "pending" | "issued" | "revoked";
};

export type VerifiedCertificate = Pick<CertificateRecord, "certificate_id" | "recipient_name" | "programme"> & { issue_date: string };

export function validCertificateDate(value: string) {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(value)) return false;
  const date = new Date(value + "T00:00:00Z");
  return Number.isFinite(date.getTime()) && date.toISOString().slice(0, 10) === value;
}

export function validateCertificate(input: CertificateInput): CertificateInput {
  const row = {
    certificate_id: input.certificate_id.trim().toUpperCase(),
    recipient_name: input.recipient_name.trim(),
    programme: input.programme.trim(),
    register_date: input.register_date.trim(),
  };
  if (!certificateIdPattern.test(row.certificate_id) || row.certificate_id.length > 80 ||
      !row.recipient_name || row.recipient_name.length > 150 ||
      !row.programme || row.programme.length > 200 || !validCertificateDate(row.register_date)) {
    throw new Error("Invalid certificate details. Check the ID, recipient, programme and date.");
  }
  return row;
}
