
"use client";

import { useActionState } from "react";
import { useFormStatus } from "react-dom";
import { LogOut, LoaderCircle } from "lucide-react";

import {
  logout,
  type LogoutState,
} from "@/app/admin/actions";

const initialState: LogoutState = {
  error: "",
};

function LogoutSubmitButton() {
  const { pending } = useFormStatus();

  return (
    <button
      type="submit"
      disabled={pending}
      aria-busy={pending}
      className="flex w-full items-center gap-3 rounded-lg px-4 py-3 text-sm font-medium text-slate-200 transition hover:bg-white/10 hover:text-white disabled:cursor-not-allowed disabled:opacity-60"
    >
      {pending ? (
        <LoaderCircle
          className="h-5 w-5 animate-spin"
          aria-hidden="true"
        />
      ) : (
        <LogOut
          className="h-5 w-5"
          aria-hidden="true"
        />
      )}

      <span>
        {pending ? "Signing out..." : "Sign Out"}
      </span>
    </button>
  );
}

export default function LogoutButton() {
  const [state, formAction] = useActionState(
    logout,
    initialState
  );

  return (
    <form action={formAction}>
      <LogoutSubmitButton />

      {state.error && (
        <p
          role="alert"
          className="px-4 py-2 text-xs text-red-200"
        >
          {state.error}
        </p>
      )}
    </form>
  );
}
