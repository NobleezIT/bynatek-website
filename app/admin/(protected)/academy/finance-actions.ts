"use server";

import { revalidatePath } from "next/cache";
import { requirePermission } from "@/lib/auth/server";
import type { StaffPermission } from "@/lib/auth/types";
import { CustomerOperationError } from "@/lib/customers/rpc";
import { InputValidationError } from "@/lib/customers/validation";
import * as S from "@/lib/academy/finance";

export type AcademyActionState = { error?: string; field?: string; success?: string; id?: string };
type Operation = (input: unknown) => Promise<string>;

function parseForm(form: FormData, fields: readonly string[]): Record<string, unknown> {
  const input: Record<string, unknown> = {};
  for (const field of fields) {
    const values = form.getAll(field);
    if (values.length > 1 || (values.length === 1 && typeof values[0] !== "string")) {
      throw new InputValidationError(field, "Expected a single text value.");
    }
    const value = values[0] as string | undefined;
    if (field === "is_active" || field === "instalments_allowed") {
      if (value !== "true" && value !== "false") throw new InputValidationError(field, "Select true or false.");
      input[field] = value === "true";
    } else if (["display_order", "default_duration_hours", "capacity", "reservation_duration_hours"].includes(field)) {
      if (field === "default_duration_hours" && (value == null || value === "")) input[field] = null;
      else {
        if (value == null || !/^\d{1,10}$/.test(value)) throw new InputValidationError(field, "Enter a whole number.");
        input[field] = Number(value);
      }
    } else if (field === "allocations") {
      if (value == null || value.length > 200000) throw new InputValidationError(field, "Invalid array input.");
      try { input[field] = JSON.parse(value); }
      catch { throw new InputValidationError(field, "Invalid JSON array."); }
    } else input[field] = value ?? null;
  }
  return input;
}

async function execute(permission: StaffPermission, operation: Operation, fields: readonly string[], form: FormData): Promise<AcademyActionState> {
  await requirePermission(permission);
  let id: string;
  try {
    id = await operation(parseForm(form, fields));
  } catch (error) {
    if (error instanceof InputValidationError) return { error: error.message, field: error.field };
    if (error instanceof CustomerOperationError) return { error: error.message };
    throw error;
  }
  revalidatePath("/admin");
  revalidatePath("/admin/academy", "layout");
  revalidatePath("/academy", "layout");
  return { success: "Changes saved.", id };
}

export async function createAcademyEnrollmentAction(_previous: AcademyActionState, form: FormData): Promise<AcademyActionState> {
  return execute("academy.enrollments.manage", S.createAcademyEnrollment, ["registration_id", "discount_amount", "discount_reason", "instalments_allowed", "required_initial_payment"], form);
}

export async function reserveAcademyEnrollmentAction(_previous: AcademyActionState, form: FormData): Promise<AcademyActionState> {
  return execute("academy.enrollments.manage", S.reserveAcademyEnrollment, ["id", "expected_updated_at"], form);
}

export async function releaseAcademyReservationAction(_previous: AcademyActionState, form: FormData): Promise<AcademyActionState> {
  return execute("academy.enrollments.manage", S.releaseAcademyReservation, ["id", "expected_updated_at", "reason"], form);
}

export async function transitionAcademyEnrollmentAction(_previous: AcademyActionState, form: FormData): Promise<AcademyActionState> {
  return execute("academy.enrollments.manage", S.transitionAcademyEnrollment, ["id", "expected_updated_at", "status", "reason"], form);
}

export async function recordAcademyPaymentAction(_previous: AcademyActionState, form: FormData): Promise<AcademyActionState> {
  return execute("academy.payments.record", S.recordAcademyPayment, ["submission_id", "customer_id", "amount", "method", "transaction_reference", "payment_date", "notes"], form);
}

export async function verifyAcademyPaymentAction(_previous: AcademyActionState, form: FormData): Promise<AcademyActionState> {
  return execute("academy.payments.verify", S.verifyAcademyPayment, ["id", "expected_updated_at", "status", "notes"], form);
}

export async function confirmAndAllocateAcademyPaymentAction(_previous: AcademyActionState, form: FormData): Promise<AcademyActionState> {
  return execute("academy.payments.verify", S.confirmAndAllocateAcademyPayment, [
    "submission_id", "id", "expected_updated_at", "registration_id", "amount", "notes",
  ], form);
}

export async function allocateAcademyPaymentAction(_previous: AcademyActionState, form: FormData): Promise<AcademyActionState> {
  return execute("academy.payments.verify", S.allocateAcademyPayment, ["submission_id", "payment_id", "enrollment_id", "amount", "notes"], form);
}

export async function reverseAcademyPaymentAction(_previous: AcademyActionState, form: FormData): Promise<AcademyActionState> {
  return execute("academy.fees.manage", S.reverseAcademyPayment, ["submission_id", "payment_id", "amount", "reason", "allocations"], form);
}

