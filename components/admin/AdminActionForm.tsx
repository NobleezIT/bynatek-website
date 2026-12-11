import type { ReactNode } from "react";

type Feedback = { error?: string; field?: string; success?: string };

export function AdminActionFeedback({ state, reloadHref, reloadLabel = "Reload records" }: {
  state: Feedback;
  reloadHref?: string;
  reloadLabel?: string;
}) {
  return (
    <>
      {state.error && (
        <p role="alert" className="text-sm text-red-700">
          {state.field ? `${state.field.replaceAll("_", " ")}: ` : ""}{state.error}
        </p>
      )}
      {state.success && (
        <p role="status" className="text-sm text-green-700">
          {state.success}
          {reloadHref && <> <a href={reloadHref} className="underline">{reloadLabel}</a></>}
        </p>
      )}
    </>
  );
}

export function AdminActionForm({ submit, state, pending, label, children, reloadHref, reloadLabel }: {
  submit: (data: FormData) => void;
  state: Feedback;
  pending: boolean;
  label: string;
  children: ReactNode;
  reloadHref?: string;
  reloadLabel?: string;
}) {
  return (
    <form action={submit} aria-busy={pending} className="space-y-4 rounded-xl border border-slate-200 bg-white p-5">
      <fieldset disabled={pending || !!state.success} className="min-w-0 space-y-4">
        {children}
        <button type="submit" className="rounded-lg bg-primary px-4 py-2 text-white disabled:opacity-50">
          {pending ? "Saving…" : label}
        </button>
      </fieldset>
      <AdminActionFeedback state={state} reloadHref={reloadHref} reloadLabel={reloadLabel} />
    </form>
  );
}
