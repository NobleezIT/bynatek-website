import { formatAdminValue } from "@/lib/admin/date-time";
import type { ServiceDepartment } from "@/lib/services/types";
import { IssueProofLink } from "./IssueProofLink";

export function PaymentProofs({ department, quotationId, canIssue, proofs }: {
  department: ServiceDepartment;
  quotationId: string;
  canIssue: boolean;
  proofs: { id: string; uploaded_at: string }[];
}) {
  return (
    <details className="space-y-3">
      <summary className="cursor-pointer text-secondary underline">Payment proof ({proofs.length})</summary>
      {proofs.length > 0 ? (
        <ul className="space-y-2 text-sm">
          {proofs.map(proof => <li key={proof.id}>
            <a className="text-secondary underline" href={`/api/admin/services/payment-proof/${proof.id}?department=${department}`}>
              Download proof submitted {formatAdminValue("uploaded_at", proof.uploaded_at)}
            </a>
          </li>)}
        </ul>
      ) : <p className="text-sm">No proof uploaded.</p>}
      <p className="text-sm">Verify the payment independently against the bank or payment records before confirming it.</p>
      {canIssue && <IssueProofLink department={department} quotationId={quotationId} />}
    </details>
  );
}
