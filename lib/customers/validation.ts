import "server-only";
import * as C from "./constants";
import type { CustomerIdentity, CustomerInput, CustomerFilters, RegistrationInput, RegistrationFilters, DuplicateConfirmation, PageInput } from "./types";

export class InputValidationError extends Error {
  constructor(public readonly field: string, message: string) { super(message); this.name = "InputValidationError"; }
}
export function inputRecord(value: unknown): Record<string, unknown> {
  if (!value || typeof value !== "object" || Array.isArray(value)) throw new InputValidationError("input", "Invalid input.");
  return value as Record<string, unknown>;
}
export function text(value: unknown, field: string, max: number, required: true): string;
export function text(value: unknown, field: string, max: number, required?: false): string | null;
export function text(value: unknown, field: string, max: number, required = false): string | null {
  if (value == null) value = "";
  if (typeof value !== "string") throw new InputValidationError(field, "Expected text.");
  const result = value.trim();
  if (result.includes("\0") || Array.from(result).length > max || (required && !result)) throw new InputValidationError(field, `Enter ${required ? "1 to" : "at most"} ${max} characters.`);
  return result || null;
}
export function choice<T extends string>(value: unknown, field: string, allowed: readonly T[]): T {
  if (typeof value !== "string" || !allowed.includes(value as T)) throw new InputValidationError(field, "Invalid selection.");
  return value as T;
}
export function optionalChoice<T extends string>(value: unknown, field: string, allowed: readonly T[]): T | null {
  return value == null || value === "" ? null : choice(value, field, allowed);
}
export function uuid(value: unknown, field: string): string {
  const result = text(value, field, 36, true);
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(result)) throw new InputValidationError(field, "Invalid identifier.");
  return result.toLowerCase();
}
export function optionalUuid(value: unknown, field: string): string | null { return value == null || value === "" ? null : uuid(value, field); }
export function timestamp(value: unknown, field = "expected_updated_at"): string {
  const result = text(value, field, 64, true);
  if (!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,6})?(?:Z|[+-]\d{2}:\d{2})$/.test(result) || !Number.isFinite(Date.parse(result))) throw new InputValidationError(field, "Invalid timestamp.");
  // Preserve PostgreSQL microseconds for optimistic concurrency checks.
  return result;
}
export function contact(value: Record<string, unknown>): { email: string | null; phone: string | null } {
  const email = text(value.email, "email", 254)?.toLowerCase() ?? null;
  if (email && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) throw new InputValidationError("email", "Enter a valid email address.");
  let phone = text(value.phone, "phone", 64)?.replace(/[\s().-]+/g, "") ?? null;
  if (phone) {
    if (/^0[0-9]{10}$/.test(phone)) phone = "+234" + phone.slice(1);
    else if (/^234[0-9]{10}$/.test(phone)) phone = "+" + phone;
    else if (phone.startsWith("00")) phone = "+" + phone.slice(2);
    if (!/^\+[1-9][0-9]{7,14}$/.test(phone)) throw new InputValidationError("phone", "Enter a valid international or Nigerian phone number.");
  }
  if (!email && !phone) throw new InputValidationError("email", "Provide an email address or phone number.");
  return { email, phone };
}
export function validateCustomerIdentity(value: unknown): CustomerIdentity {
  const v = inputRecord(value);
  const customer_type = choice(v.customer_type, "customer_type", C.CUSTOMER_TYPES);
  const organisation_name = text(v.organisation_name, "organisation_name", 200);
  if ((customer_type === "organisation") !== Boolean(organisation_name)) throw new InputValidationError("organisation_name", "Organisation name is required only for organisations.");
  return { customer_type, full_name: text(v.full_name, "full_name", 150, true), organisation_name, ...contact(v), state: text(v.state, "state", 100), city: text(v.city, "city", 100) };
}
export function validateCustomerInput(value: unknown): CustomerInput {
  const v = inputRecord(value);
  return { ...validateCustomerIdentity(v), source: choice(v.source, "source", C.CUSTOMER_SOURCES) };
}
export function validateRegistrationInput(value: unknown): RegistrationInput {
  const v = inputRecord(value);
  return { ...validateCustomerInput(v), department: choice(v.department, "department", C.REGISTRATION_DEPARTMENTS), enquiry_id: optionalUuid(v.enquiry_id, "enquiry_id") };
}
export function validateDuplicateConfirmation(value: unknown): DuplicateConfirmation {
  const v = inputRecord(value);
  const token = text(v.duplicate_review_token, "duplicate_review_token", 64);
  if (token && !/^[0-9a-f]{64}$/.test(token)) throw new InputValidationError("duplicate_review_token", "Invalid review token.");
  const reason = optionalChoice(v.duplicate_review_reason, "duplicate_review_reason", C.DUPLICATE_REVIEW_REASONS);
  if (reason && !token) throw new InputValidationError("duplicate_review_token", "Review the potential duplicates first.");
  return { duplicate_review_reason: reason, duplicate_review_token: token };
}
export function pagination(v: Record<string, unknown>): PageInput {
  const limit = v.limit ?? 25, offset = v.offset ?? 0;
  if (typeof limit !== "number" || !Number.isInteger(limit) || limit < 1 || limit > 100) throw new InputValidationError("limit", "Invalid page size.");
  if (typeof offset !== "number" || !Number.isInteger(offset) || offset < 0 || offset > 2147483647) throw new InputValidationError("offset", "Invalid page offset.");
  return { limit, offset };
}
export function validateCustomerFilters(value: unknown): CustomerFilters {
  const v = inputRecord(value);
  return { ...pagination(v), search: text(v.search, "search", 150), status: optionalChoice(v.status, "status", C.CUSTOMER_STATUSES), department: optionalChoice(v.department, "department", C.CUSTOMER_DEPARTMENTS) };
}
export function validateRegistrationFilters(value: unknown): RegistrationFilters {
  const v = inputRecord(value);
  return { ...pagination(v), status: optionalChoice(v.status, "status", C.REGISTRATION_STATUSES), department: optionalChoice(v.department, "department", C.REGISTRATION_DEPARTMENTS), request_id: optionalUuid(v.request_id, "request_id") };
}
