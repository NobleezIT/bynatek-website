
import { ShieldCheck } from "lucide-react";

import { requirePermission } from "@/lib/auth/server";
import { ROLE_LABELS } from "@/lib/auth/permissions";

export default async function AdminDashboard() {
  const staff = await requirePermission(
    "dashboard.access"
  );

  return (
    <main className="flex min-h-screen items-center justify-center p-6">

      <div className="w-full max-w-lg rounded-2xl border border-slate-200 bg-white p-10 text-center shadow-sm">

        <ShieldCheck className="mx-auto mb-5 h-16 w-16 text-green-600" />

        <h1 className="text-2xl font-bold text-primary">
          Authentication Successful
        </h1>

        <h2 className="mt-4 text-xl font-semibold text-slate-700">
          Welcome, {staff.fullName}
        </h2>

        <p className="mt-2 text-sm text-slate-500">
          {staff.email}
        </p>

        <div className="mt-5 flex flex-wrap justify-center gap-2">

          {staff.roles.map((role) => (
            <span
              key={role}
              className="rounded-full bg-primary/10 px-4 py-2 text-xs font-semibold text-primary"
            >
              {ROLE_LABELS[role]}
            </span>
          ))}

        </div>

        <p className="mt-5 text-slate-500">
          You have successfully accessed the Bynatek
          administration portal.
        </p>

        <div className="mt-6 rounded-lg bg-slate-100 p-4 text-sm text-slate-600">
          Administrator dashboard under development.
        </div>

      </div>

    </main>
  );
}
