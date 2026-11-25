
"use client";

import { useState } from "react";
import { useFormStatus } from "react-dom";
import { LogOut, LoaderCircle } from "lucide-react";

import { logout } from "@/app/admin/actions";

function LogoutSubmitButton() {
  const { pending } = useFormStatus();

  return (
    <button
      type="submit"
      disabled={pending}
      className="flex w-full items-center gap-3 rounded-lg px-4 py-3 text-sm font-medium text-slate-200 transition hover:bg-white/10 hover:text-white disabled:cursor-not-allowed disabled:opacity-60"
    >
      {pending ? (
        <LoaderCircle className="h-5 w-5 animate-spin" />
      ) : (
        <LogOut className="h-5 w-5" />
      )}

      <span>
        {pending ? "Signing out..." : "Sign Out"}
      </span>
    </button>
  );
}

export default function LogoutButton() {
  const [error, setError] = useState("");

  async function handleLogout() {
    setError("");

    // Allow Next.js to handle the successful redirect.
    await logout();
  }

  return (
    <form action={handleLogout}>
      <LogoutSubmitButton />

      {error && (
        <p role="alert" className="px-4 py-2 text-xs text-red-200">
          {error}
        </p>
      )}
    </form>
  );
}
