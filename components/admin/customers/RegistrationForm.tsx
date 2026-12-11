"use client";
import { AdminActionFeedback } from "@/components/admin/AdminActionForm";
import { readable } from "@/components/admin/academy/RecordPresentation";
import { useActionState } from "react";
import { registrationAction } from "@/app/admin/(protected)/customers/registrations/actions";
import {
  CUSTOMER_TYPES,
  CUSTOMER_SOURCES,
  DUPLICATE_REVIEW_REASONS,
} from "@/lib/customers/constants";
import type {
  RegistrationRequest,
  RegistrationDepartment,
} from "@/lib/customers/types";
const control = "block w-full rounded-lg border border-slate-300 p-2 text-sm";
const button =
  "rounded-lg bg-primary px-4 py-2 text-sm text-white disabled:opacity-50";
export default function RegistrationForm({
  request: r,
  departments = [],
  admin = false,
  canCancel = false,
  initialSubmissionKey,
}: {
  request?: RegistrationRequest;
  departments?: RegistrationDepartment[];
  admin?: boolean;
  canCancel?: boolean;
  initialSubmissionKey?: string;
}) {
  const [state, action, pending] = useActionState(registrationAction, {});
  return (
    <form
      action={action}
      aria-busy={pending}
      className="space-y-4 rounded-xl border border-slate-200 bg-white p-5"
    >
      <AdminActionFeedback state={state} />
      {!r ? (
        <>
          <input
            type="hidden"
            name="submission_key"
            value={state.submissionKey ?? initialSubmissionKey}
          />
          <div className="grid gap-4 sm:grid-cols-2">
            <label>
              Customer type
              <select name="customer_type" className={control}>
                {CUSTOMER_TYPES.map((t) => (
                  <option key={t} value={t}>{readable(t)}</option>
                ))}
              </select>
            </label>
            <label>
              Source
              <select name="source" defaultValue="manual" className={control}>
                {CUSTOMER_SOURCES.map((t) => (
                  <option key={t} value={t}>{readable(t)}</option>
                ))}
              </select>
            </label>
            <label>
              Department
              <select name="department" defaultValue="" required className={control}>
                <option value="">Select a department</option>
                {departments.map((t) => (
                  <option key={t} value={t}>{readable(t)}</option>
                ))}
              </select>
            </label>
            {(
              [
                ["full_name", "Full name", 150, true],
                ["organisation_name", "Organisation", 200, false],
                ["email", "Email", 254, false],
                ["phone", "Phone", 64, false],
                ["state", "State", 100, false],
                ["city", "City", 100, false],
              ] as const
            ).map(([k, l, m, req]) => (
              <label key={k}>
                {l}
                <input
                  name={k}
                  maxLength={m}
                  required={req}
                  className={control}
                />
              </label>
            ))}
          </div>
          <label>
            Existing customer reference (optional)
            <input
              name="customer_reference"
              maxLength={27}
              className={control}
            />
          </label>
          <p className="text-sm text-slate-600">
            Use a reference from the customer directory after confirming the
            customer independently. The customer must already belong to this
            department.
          </p>
          <button
            disabled={pending}
            name="intent"
            value="submit"
            className={button}
          >
            Register customer
          </button>
        </>
      ) : (
        <>
          <input type="hidden" name="request_id" value={r.id} />
          <input
            type="hidden"
            name="expected_updated_at"
            value={r.updated_at}
          />
          {admin && (r.status === "pending" || r.status === "under_review") && (
            <>
              <label>
                Review notes (record how you verified identity or why you
                rejected the request)
                <textarea
                  name="review_notes"
                  required
                  maxLength={2000}
                  className={control}
                />
              </label>
              <button
                disabled={pending}
                formNoValidate
                name="intent"
                value="review"
                className={button}
              >
                Review duplicates
              </button>
              {state.review && (
                <section className="space-y-3">
                  <p>{state.review.match_count} potential matches</p>
                  {state.review.candidates.map((c) => (
                    <p key={c.customer_id}>
                      <a
                        className="underline"
                        href={`/admin/customers/${c.customer_id}`}
                        target="_blank"
                        rel="noreferrer"
                      >
                        {c.customer_reference}
                      </a>{" "}
                      · {c.full_name} · {c.email} · {c.phone} ·{" "}
                      {c.customer_status}
                    </p>
                  ))}
                  <input
                    type="hidden"
                    name="duplicate_review_token"
                    value={state.review.review_token}
                  />
                  <label>
                    Existing customer (leave blank to create new)
                    <select name="existing_customer_id" className={control}>
                      <option value="">Create new customer</option>
                      {state.review.candidates
                        .filter(
                          (c) =>
                            (c.customer_status === "prospect" ||
                              c.customer_status === "active") &&
                            c.customer_type === r.customer_type,
                        )
                        .map((c) => (
                          <option key={c.customer_id} value={c.customer_id}>
                            {c.customer_reference} — {c.full_name}
                          </option>
                        ))}
                    </select>
                  </label>
                  <label>
                    Reason for separate record, if matches exist
                    <select name="duplicate_review_reason" className={control}>
                      <option value="">Select if applicable</option>
                      {DUPLICATE_REVIEW_REASONS.map((t) => (
                        <option key={t} value={t}>{readable(t)}</option>
                      ))}
                    </select>
                  </label>
                  <button
                    disabled={pending}
                    name="intent"
                    value="approve"
                    className={button}
                  >
                    Approve registration
                  </button>
                </section>
              )}
              <button
                disabled={pending}
                name="intent"
                value="reject"
                className={button}
              >
                Reject registration
              </button>
            </>
          )}
          {canCancel && (
            <button
              disabled={pending}
              formNoValidate
              name="intent"
              value="cancel"
              className={button}
            >
              Cancel request
            </button>
          )}
        </>
      )}
    </form>
  );
}
