import "server-only";
import { requirePermission, requireRole } from "@/lib/auth/server";
import type { StaffPermission } from "@/lib/auth/types";
import { createClient } from "@/lib/supabase/server";
export class CustomerOperationError extends Error {
  constructor(public readonly code: string, message: string) { super(message); this.name = "CustomerOperationError"; }
}
export async function callRpc<T>(permission: StaffPermission, name: string, args: Record<string, unknown> = {}, superOnly = false): Promise<T> {
  await requirePermission(permission);
  if (superOnly) await requireRole("super_admin");
  const client = await createClient();
  const { data, error } = await client.rpc(name, args);
  if (error) {
    const messages: Record<string,string> = { "42501": "Operation not authorised.", "40001": "The record or duplicate review has changed. Refresh and try again.", "P0001": "The operation requires review or is not allowed in the current state.", "22023": "Invalid input.", "23514": "The supplied values violate a record requirement.", "23505": "A conflicting record exists.", "P0002": "Record unavailable." };
    throw new CustomerOperationError(error.code, messages[error.code] ?? "Unable to complete the operation.");
  }
  if (data === null || data === undefined) throw new CustomerOperationError("NO_DATA", "Record unavailable.");
  return data as T;
}
export function rpcArgs(values: Record<string, unknown>): Record<string, unknown> {
  return Object.fromEntries(Object.entries(values).map(([key,value]) => [`p_${key}`,value]));
}
