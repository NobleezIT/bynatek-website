
import { createClient } from "@/lib/supabase/server";
import { redirect } from "next/navigation";
import { connection } from "next/server";

export default async function ProtectedLayout({
  children,
}: {
  children: React.ReactNode;
}) {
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
      .select("id")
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

  return <>{children}</>;
}
