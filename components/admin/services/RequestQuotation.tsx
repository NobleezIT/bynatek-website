import Link from "next/link";
import { toWatInput } from "@/lib/admin/date-time";
import { readable, Status } from "@/components/admin/academy/RecordPresentation";
import { Field } from "@/components/admin/academy/ManagementForm";
import * as A from "@/app/admin/(protected)/services/actions";
import { listServiceQuotationItems, listServiceQuotations } from "@/lib/services/reads";
import type { ServiceDepartment, ServiceRow } from "@/lib/services/types";
import { OperationsForm, Items } from "./OperationsForm";

const value = (row: ServiceRow, key: string) => String(row[key] ?? "");

export async function RequestQuotation({ request, department, back, quotationPath, manage }: {
  request: ServiceRow;
  department: ServiceDepartment;
  back: string;
  quotationPath: string;
  manage: boolean;
}) {
  const requestId = value(request, "id");
  const quotations = await listServiceQuotations({ department, parent_id: requestId, limit: 100 });
  const draft = quotations.find(q => q.status === "draft");
  const issued = quotations.find(q => q.status === "issued");
  const accepted = quotations.find(q => q.status === "accepted");
  const current = accepted ?? issued ?? draft;
  const editable = manage && !!request.customer_id && ["quotation_pending", "quoted"].includes(value(request, "status"));
  if (!editable && !current) return null;

  const items = editable && draft
    ? await listServiceQuotationItems({ department, parent_id: draft.id, limit: 100 })
    : [];

  return (
    <section aria-label="Quotation" className="space-y-4">
      <h2 className="font-semibold text-primary">Quotation</h2>
      {current && (
        <p>
          <Link href={`${quotationPath}?id=${current.id}`} className="text-secondary underline">
            {value(current, "quotation_reference")}
          </Link>
          {" "}<Status value={value(current, "status")} />{" · ₦"}{value(current, "total_amount")}
        </p>
      )}
      {manage && issued && (
        <OperationsForm
          key={value(issued, "updated_at")}
          action={A.resolveServiceQuotationAction}
          fixed={{ id: issued.id, expected_updated_at: issued.updated_at, status: "accepted", reason: null }}
          label="Record customer acceptance"
          back={back}
        >
          <Field name="method" label="Actual acceptance method" options={
            ["email", "whatsapp", "signed_document", "phone", "in_person", "other"].map(method => (
              { value: method, label: readable(method) }
            ))
          } required />
          <Field name="evidence" label="Acceptance evidence or reference" multiline required />
        </OperationsForm>
      )}
      {editable && (
        <OperationsForm
          key={draft ? value(draft, "updated_at") : value(request, "updated_at")}
          action={A.prepareAndIssueServiceQuotationAction}
          fixed={{ id: requestId, expected_updated_at: request.updated_at, draft_id: draft?.id ?? null,
            draft_updated_at: draft?.updated_at ?? null }}
          label={issued ? "Issue revised quotation" : "Issue quotation"}
          back={back}
          items
        >
          <Field name="scope" label="Scope of work" value={value(draft ?? {}, "scope_of_work")} multiline required />
          <Field name="timeframe" label="Delivery timeframe" value={value(draft ?? {}, "delivery_timeframe")} required />
          <Field name="terms" label="Terms" value={value(draft ?? {}, "terms")} multiline required />
          <Field name="payment_terms" label="Payment terms" value={value(draft ?? {}, "payment_terms")} multiline required />
          <label className="block space-y-1 text-sm font-medium">
            <span>Valid until (WAT)</span>
            <input name="valid_until_local" type="datetime-local"
              defaultValue={toWatInput(value(draft ?? {}, "valid_until"))} required
              className="block w-full rounded-lg border border-slate-300 bg-white px-3 py-2 text-slate-900" />
          </label>
          <Items initial={items.map(item => ({
            description: value(item, "description"), quantity: value(item, "quantity"), unit_price: value(item, "unit_price"),
          }))} />
          <Field name="discount" label="Discount amount (NGN)" value={value(draft ?? {}, "discount_amount") || "0"} required />
          <Field name="tax" label="Tax amount (NGN)" value={value(draft ?? {}, "tax_amount") || "0"} required />
          <Field name="initial" label="Required initial payment (NGN)" value={value(draft ?? {}, "required_initial_payment") || "0"} required />
          <p className="text-sm">Issuing saves the items and terms. Share the issued quotation with the customer through your usual channel.</p>
        </OperationsForm>
      )}
    </section>
  );
}
