"use client";
import { useActionState } from "react";
import { issueServiceProofLink } from "@/app/admin/(protected)/services/proof-actions";
import { AdminActionFeedback } from "@/components/admin/AdminActionForm";

export function IssueProofLink({ department, quotationId }: { department: string; quotationId: string }) {
  const [state, submit, pending] = useActionState(issueServiceProofLink, {});
  return (
    <form action={submit} aria-busy={pending} className="space-y-3">
      <input type="hidden" name="department" value={department} />
      <input type="hidden" name="quotation_id" value={quotationId} />
      <button type="submit" disabled={pending} className="rounded-lg bg-primary px-4 py-2 text-white disabled:opacity-50">
        {pending ? "Creating link…" : "Create private upload link"}
      </button>
      <p className="text-sm">Share the link only with the intended customer. It expires in seven days. Creating a new link invalidates earlier unused links.</p>
      <AdminActionFeedback state={state} />
      {state.url && (
        <label className="block text-sm font-medium">
          Private upload link
          <input type="text" readOnly value={state.url} className="block w-full rounded border p-2"
            onFocus={event => event.currentTarget.select()} />
        </label>
      )}
    </form>
  );
}
