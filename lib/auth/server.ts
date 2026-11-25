import "server-only";

import { cache } from "react";
import { redirect } from "next/navigation";
import { connection } from "next/server";

import { createClient } from "@/lib/supabase/server";

import {
  STAFF_ROLES,
  type StaffRole,
  type StaffPermission,
  type AuthenticatedStaff,
} from "./types";

import { hasPermission } from "./permissions";

export const getAuthenticatedStaff = cache(
  async (): Promise<AuthenticatedStaff | null> => {
    await connection();

    const supabase = await createClient();

    const {
      data: { user },
      error: authError,
    } = await supabase.auth.getUser();

    if (authError || !user) {
      return null;
    }

    const { data: profile, error: profileError } =
      await supabase
        .from("staff_profiles")
        .select("id, full_name, is_active")
        .eq("id", user.id)
        .eq("is_active", true)
        .maybeSingle();

    if (profileError || !profile) {
      return null;
    }

    const { data: assignments, error: rolesError } =
      await supabase
        .from("staff_roles")
        .select("role_id")
        .eq("staff_id", user.id);

    if (rolesError || !assignments?.length) {
      return null;
    }

    const roleIds = assignments.map(
      (assignment) => assignment.role_id
    );

    const { data: roleRecords, error: roleError } =
      await supabase
        .from("roles")
        .select("slug")
        .in("id", roleIds);

    if (roleError || !roleRecords?.length) {
      return null;
    }

    const roles = roleRecords
      .map((role) => role.slug)
      .filter(
        (slug): slug is StaffRole =>
          STAFF_ROLES.includes(slug as StaffRole)
      );

    if (!roles.length) {
      return null;
    }

    return {
      id: user.id,
      email: user.email ?? "",
      fullName: profile.full_name,
      roles,
    };
  }
);

export async function requireStaff(): Promise<AuthenticatedStaff> {
  const staff = await getAuthenticatedStaff();

  if (!staff) {
    redirect("/admin/login");
  }

  return staff;
}

export async function requirePermission(
  permission: StaffPermission
): Promise<AuthenticatedStaff> {
  const staff = await requireStaff();

  if (!hasPermission(staff.roles, permission)) {
    redirect("/admin/unauthorised");
  }

  return staff;
}

export async function requireRole(
  role: StaffRole
): Promise<AuthenticatedStaff> {
  const staff = await requireStaff();

  if (!staff.roles.includes(role)) {
    redirect("/admin/unauthorised");
  }

  return staff;
}
