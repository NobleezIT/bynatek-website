import "server-only";
import { createClient } from "@supabase/supabase-js";
import type { PublicService, PublicServiceDepartment } from "./public-types";

export async function listPublicServices(department: PublicServiceDepartment): Promise<PublicService[]> {
  const client = createClient(process.env.NEXT_PUBLIC_SUPABASE_URL!, process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY!, {
    auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
    global: { fetch: (input, init) => fetch(input, { ...init, cache: "no-store" }) },
  });
  const { data, error } = await client.rpc("list_public_service_catalogue", { p_department: department });
  if (error) throw new Error("Public service catalogue unavailable");
  return (data ?? []) as PublicService[];
}
