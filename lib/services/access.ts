import "server-only";

import { redirect } from "next/navigation";
import { requireStaff } from "@/lib/auth/server";
import { createClient } from "@/lib/supabase/server";
import type { ServiceDepartment } from "./types";

export async function requireServiceWorkspace(department: ServiceDepartment) {
  await requireStaff();
  const supabase = await createClient();
  const { data, error } = await supabase.rpc("can_access_service_workspace", {
    p_department: department,
  });
  if (error) throw new Error("Unable to check service department access.");
  if (data !== true) redirect("/admin/unauthorised");
}
