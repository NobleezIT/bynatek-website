
"use server";

import { createClient } from "@/lib/supabase/server";
import { redirect } from "next/navigation";

export type LoginState = {
  error: string;
};

export async function login(
  previousState: LoginState,
  formData: FormData
): Promise<LoginState> {
  const email = String(formData.get("email") ?? "").trim();
  const password = String(formData.get("password") ?? "");

  if (!email || !password) {
    return {
      error: "Please enter your email and password.",
    };
  }

  const supabase = await createClient();

  const { data, error } =
    await supabase.auth.signInWithPassword({
      email,
      password,
    });

  if (error || !data.user) {
    return {
      error: "Unable to sign in. Check your credentials and try again.",
    };
  }

  const { data: profile, error: profileError } =
    await supabase
      .from("staff_profiles")
      .select("id, is_active")
      .eq("id", data.user.id)
      .eq("is_active", true)
      .maybeSingle();

  if (profileError || !profile) {
    await supabase.auth.signOut();

    return {
      error: "You are not authorised to access this portal.",
    };
  }

  const { data: roles, error: rolesError } =
    await supabase
      .from("staff_roles")
      .select("role_id")
      .eq("staff_id", data.user.id)
      .limit(1);

  if (rolesError || !roles?.length) {
    await supabase.auth.signOut();

    return {
      error: "You are not authorised to access this portal.",
    };
  }

  redirect("/admin");
}
