import "server-only";
import { createClient } from "@supabase/supabase-js";
import { publicAcademyCohortIds } from "./public-cohorts";

export type PublicCohort = {
  cohort_id: string; course_slug: string; course_title: string;
  category_name: string; short_description: string; difficulty_level: string;
  cohort_name: string; delivery_mode: string; start_date: string; end_date: string;
  fee: number; currency: string; instalments_allowed: boolean;
  minimum_initial_payment: number; registration_closes_at: string;
};

export async function getPublicCatalogue(): Promise<PublicCohort[]> {
  const approved = publicAcademyCohortIds();
  if (approved.size === 0) return [];
  const client = createClient(process.env.NEXT_PUBLIC_SUPABASE_URL!, process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY!, {
    auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
    global: { fetch: (input, init) => fetch(input, { ...init, cache: "no-store" }) },
  });
  const { data, error } = await client.rpc("list_public_academy_catalogue");
  if (error) throw new Error("Public Academy catalogue unavailable");
  return ((data ?? []) as PublicCohort[]).filter(cohort => approved.has(cohort.cohort_id.toLowerCase()));
}
