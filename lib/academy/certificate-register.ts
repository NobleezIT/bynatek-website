import { validateCertificate, type CertificateInput } from "./certificates";

const headers = ["Certificate ID", "Participant Name", "Programme", "Date of Issue", "Issuance Status", "Approved Issuer Version"];

function parseCsv(source: string) {
  const rows: string[][] = [];
  let row: string[] = [];
  let field = "";
  let quoted = false;
  let closed = false;

  function endField() {
    row.push(field);
    field = "";
    closed = false;
  }
  function endRow() {
    endField();
    if (row.some(value => value.trim())) rows.push(row);
    row = [];
  }

  const text = source.replace(/^\uFEFF/, "");
  for (let index = 0; index < text.length; index++) {
    const character = text[index];
    if (quoted) {
      if (character === '"' && text[index + 1] === '"') {
        field += '"';
        index++;
      } else if (character === '"') {
        quoted = false;
        closed = true;
      } else field += character;
    } else if (character === ",") endField();
    else if (character === "\n" || character === "\r") {
      if (character === "\r" && text[index + 1] === "\n") index++;
      endRow();
    } else if (character === '"' && !field && !closed) quoted = true;
    else if (closed || character === '"') throw new Error("Malformed CSV.");
    else field += character;
  }
  if (quoted) throw new Error("Malformed CSV.");
  endRow();
  return rows;
}

export function parseCertificateRegister(source: string): CertificateInput[] {
  const [heading, ...rows] = parseCsv(source);
  if (!heading || heading.length !== headers.length || !headers.every((name, i) => name === heading[i].trim())) {
    throw new Error("Use the Bynatek certificate register CSV template.");
  }
  if (!rows.length || rows.length > 250) throw new Error("Import between 1 and 250 records at a time.");
  const result = rows.map((row, index) => {
    if (row.length !== headers.length || row[4].trim().toLowerCase() !== "pending issuance" || row[5].trim()) {
      throw new Error("Row " + (index + 2) + " must be pending issuance with a blank issuer-version field.");
    }
    return validateCertificate({ certificate_id: row[0], recipient_name: row[1], programme: row[2], register_date: row[3] });
  });
  if (new Set(result.map(row => row.certificate_id)).size !== result.length) throw new Error("Duplicate certificate IDs in the CSV.");
  return result;
}
