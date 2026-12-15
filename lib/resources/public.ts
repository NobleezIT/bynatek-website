import "server-only";
import { createClient } from "@supabase/supabase-js";
import { connection } from "next/server";

export async function publicResources() {
  await connection();
  return createClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY!,
    { auth: { persistSession: false, autoRefreshToken: false } },
  ).from("resource_posts");
}
