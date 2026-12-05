import "server-only";
import { InputValidationError, text, timestamp } from "@/lib/customers/validation";
export { inputRecord, text, choice, uuid, optionalUuid, timestamp, contact } from "@/lib/customers/validation";
export function integer(v: unknown, field: string, min = 0): number {
  if (typeof v !== "number" || !Number.isInteger(v) || v < min || v > 2147483647) throw new InputValidationError(field, "Invalid integer.");
  return v;
}
export function money(v: unknown, field: string): string {
  const s = typeof v === "number" ? String(v) : v;
  if (typeof s !== "string" || !/^\d{1,12}(?:\.\d{1,2})?$/.test(s)) throw new InputValidationError(field, "Enter a nonnegative amount with at most two decimal places.");
  return s;
}
export function boolean(v: unknown, field: string): boolean {
  if (typeof v !== "boolean") throw new InputValidationError(field, "Expected a boolean.");
  return v;
}
export function date(v: unknown, field: string): string | null {
  if (v == null || v === "") return null;
  const s = text(v, field, 10, true);
  const d = new Date(s + "T00:00:00Z");
  if (!/^\d{4}-\d{2}-\d{2}$/.test(s) || !Number.isFinite(d.getTime()) || d.toISOString().slice(0,10) !== s) throw new InputValidationError(field, "Invalid date.");
  return s;
}
export function optionalTimestamp(v: unknown, field: string): string | null { return v == null || v === "" ? null : timestamp(v, field); }
export function slug(v: unknown, field: string, min: number, max: number, upper = false): string {
  const s = text(v, field, max, true);
  if (s.length < min || !(upper ? /^[A-Z0-9]+(-[A-Z0-9]+)*$/ : /^[a-z0-9]+(-[a-z0-9]+)*$/).test(s)) throw new InputValidationError(field, "Invalid slug or reference.");
  return s;
}
export function objectives(v: unknown): string[] {
  if (!Array.isArray(v) || v.length > 50) throw new InputValidationError("learning_objectives", "Expected up to 50 objectives.");
  return v.map(x => text(x, "learning_objectives", 20000, true));
}
export function curriculum(v: unknown): unknown[] {
  if (!Array.isArray(v)) throw new InputValidationError("curriculum", "Expected a curriculum array.");
  return v;
}
