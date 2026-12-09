import "server-only";
import * as V from "@/lib/academy/validation";
import { InputValidationError, pagination } from "@/lib/customers/validation";
export function validateField(value: unknown, field: string, kind: string): unknown {
  const fail = () => { throw new InputValidationError(field, "Invalid input."); };
  if (kind === "uuid") return field === "parent_id" || field === "id_filter" ? V.optionalUuid(value, field) : V.uuid(value, field);
  if (kind === "timestamptz") return V.timestamp(value, field);
  if (kind === "date") return V.date(value, field);
  if (kind === "integer") return V.integer(value, field);
  if (kind === "boolean") return V.boolean(value, field);
  if (kind === "numeric") return field === "estimated_budget" && (value == null || value === "") ? null : V.money(value, field);
  if (field === "department") return V.choice(value, field, ["professional_services", "it_solutions"] as const);
  if (field === "slug") return V.slug(value, field, 2, 160);
  if (field === "decision") return V.choice(value, field, ["verified", "rejected"] as const);
  if (kind === "text[]") {
    if (!Array.isArray(value) || value.length > 50) return fail();
    if (field === "delivery_modes" && !["remote", "onsite", "remote,onsite"].includes(value.join(","))) return fail();
    return value.map(x => V.text(x, field, 2000, true));
  }
  if (kind === "jsonb") {
    if (field === "request_details") {
      const obj = V.inputRecord(value);
      if (JSON.stringify(obj).length > 20000) return fail();
      return obj;
    }
    if (!Array.isArray(value) || value.length > 100 || (field === "items" && !value.length)) return fail();
    return value.map(x => { const r = V.inputRecord(x); return field === "items" ? {
      description: V.text(r.description, field, 2000, true), quantity: Number(V.money(r.quantity, field)), unit_price: Number(V.money(r.unit_price, field))
    } : { original_allocation_id: V.uuid(r.original_allocation_id, field), amount: Number(V.money(r.amount, field)) }; });
  }
  return V.text(value, field, 5000);
}
export function readArgs(input: unknown) {
  const v = V.inputRecord(input);
  return { department: validateField(v.department, "department", "text"), id: V.optionalUuid(v.id, "id"), parent_id: V.optionalUuid(v.parent_id, "parent_id"), ...pagination(v) };
}
