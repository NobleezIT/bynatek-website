
"use server";

import { createClient } from "@/lib/supabase/server";
import { redirect } from "next/navigation";
import { revalidatePath } from "next/cache";

export type LogoutState = {
  error: string;
};

export async function logout(
  _previousState: LogoutState
): Promise<LogoutState> {
  try {
    const supabase = await createClient();

    const { error } = await supabase.auth.signOut({
      scope: "local",
    });

    if (error) {
      return {
        error: "Unable to sign out. Please try again.",
      };
    }
  } catch {
    return {
      error: "An unexpected error occurred. Please try again.",
    };
  }

  revalidatePath("/admin", "layout");

  redirect("/admin/login");
}
