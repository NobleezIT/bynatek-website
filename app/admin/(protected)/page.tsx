
import { createClient } from "@/lib/supabase/server";
import { redirect } from "next/navigation";
import { ShieldCheck } from "lucide-react";
import { connection } from "next/server";

export default async function AdminDashboard() {
  await connection();

  const supabase = await createClient();

  const {
    data: { user },
    error: authError,
  } = await supabase.auth.getUser();

  if (authError || !user) {
    redirect("/admin/login");
  }

  const { data: profile, error: profileError } =
    await supabase
      .from("staff_profiles")
      .select("full_name")
      .eq("id", user.id)
      .eq("is_active", true)
      .maybeSingle();

  if (profileError || !profile) {
    redirect("/admin/login");
  }

  const { data: roles, error: rolesError } =
    await supabase
      .from("staff_roles")
      .select("role_id")
      .eq("staff_id", user.id)
      .limit(1);

  if (rolesError || !roles?.length) {
    redirect("/admin/login");
  }

  return (
    <main className="flex min-h-screen items-center justify-center p-6">

      <div className="w-full max-w-lg rounded-2xl border border-slate-200 bg-white p-10 text-center shadow-sm">

        <ShieldCheck className="mx-auto mb-5 h-16 w-16 text-green-600" />

        <h1 className="text-2xl font-bold text-primary">
          Authentication Successful
        </h1>

        <h2 className="mt-4 text-xl font-semibold text-slate-700">
          Welcome, {profile.full_name}
        </h2>

        <p className="mt-3 text-slate-500">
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
