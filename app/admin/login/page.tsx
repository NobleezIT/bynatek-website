
import type { Metadata } from "next";
import Image from "next/image";
import Link from "next/link";
import { ArrowLeft, ShieldCheck } from "lucide-react";

import LoginForm from "@/components/admin/LoginForm";

export const metadata: Metadata = {
  title: "Administrator Login",
};

export default function AdminLoginPage() {
  return (
    <main className="flex min-h-screen items-center justify-center px-4 py-12">

      <div className="w-full max-w-md">

        <Link
          href="/"
          className="mb-6 inline-flex items-center gap-2 text-sm font-medium text-primary hover:underline"
        >
          <ArrowLeft className="h-4 w-4" />
          Back to website
        </Link>

        <div className="rounded-2xl border border-slate-200 bg-white p-8 shadow-lg">

          <div className="mb-8 text-center">

            <Image
              src="/images/bynatek-logo.png"
              alt="Bynatek Digital Limited"
              width={120}
              height={120}
              className="mx-auto mb-4 object-contain"
              priority
            />

            <h1 className="text-2xl font-bold text-primary">
              Administrator Login
            </h1>

            <p className="mt-2 text-sm text-slate-500">
              Sign in to manage your platform.
            </p>

          </div>

          <LoginForm />

          <div className="mt-6 flex items-center justify-center gap-2 border-t border-slate-200 pt-5 text-xs text-slate-500">
            <ShieldCheck className="h-4 w-4 text-primary" />
            Authorised personnel only
          </div>

        </div>

        <p className="mt-6 text-center text-xs text-slate-500">
          © 2026 Bynatek Digital Limited. All rights reserved.
        </p>

      </div>

    </main>
  );
}
