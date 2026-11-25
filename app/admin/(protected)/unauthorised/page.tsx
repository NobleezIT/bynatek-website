
import Link from "next/link";
import { ShieldAlert, ArrowLeft } from "lucide-react";

export default function UnauthorisedPage() {
  return (
    <main className="flex min-h-screen items-center justify-center p-6">

      <div className="w-full max-w-lg rounded-2xl border border-slate-200 bg-white p-10 text-center shadow-sm">

        <ShieldAlert className="mx-auto mb-5 h-16 w-16 text-amber-500" />

        <h1 className="text-2xl font-bold text-primary">
          Access Restricted
        </h1>

        <p className="mt-4 text-slate-600">
          You do not have the required permissions to
          access this section of the administration portal.
        </p>

        <p className="mt-3 text-sm text-slate-500">
          Contact your system administrator if you believe
          you should have access.
        </p>

        <Link
          href="/admin"
          className="mt-6 inline-flex items-center justify-center gap-2 rounded-lg bg-primary px-5 py-3 font-medium text-white transition hover:bg-navy"
        >
          <ArrowLeft className="h-4 w-4" />
          Return to Dashboard
        </Link>

      </div>

    </main>
  );
}
