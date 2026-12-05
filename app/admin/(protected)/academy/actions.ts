"use server";

import { revalidatePath } from "next/cache";
import { requirePermission } from "@/lib/auth/server";
import type { StaffPermission } from "@/lib/auth/types";
import { CustomerOperationError } from "@/lib/customers/rpc";
import { InputValidationError } from "@/lib/customers/validation";
import * as S from "@/lib/academy/server";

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
    } else if (field === "learning_objectives" || field === "curriculum") {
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

export async function createAcademyCategoryAction(_previous: AcademyActionState, form: FormData): Promise<AcademyActionState> {
  return execute("academy.courses.manage", S.createAcademyCategory, ["name", "slug", "description", "display_order"], form);
}

export async function updateAcademyCategoryAction(_previous: AcademyActionState, form: FormData): Promise<AcademyActionState> {
  return execute("academy.courses.manage", S.updateAcademyCategory, ["id", "expected_updated_at", "name", "slug", "description", "display_order"], form);
}

export async function setAcademyCategoryActiveAction(_previous: AcademyActionState, form: FormData): Promise<AcademyActionState> {
  return execute("academy.courses.manage", S.setAcademyCategoryActive, ["id", "expected_updated_at", "is_active"], form);
}

export async function createAcademyCourseAction(_previous: AcademyActionState, form: FormData): Promise<AcademyActionState> {
  return execute("academy.courses.manage", S.createAcademyCourse, ["category_id", "title", "slug", "short_description", "description", "learning_objectives", "curriculum", "prerequisites", "difficulty_level", "default_duration_hours", "default_fee"], form);
}

export async function updateAcademyCourseAction(_previous: AcademyActionState, form: FormData): Promise<AcademyActionState> {
  return execute("academy.courses.manage", S.updateAcademyCourse, ["id", "expected_updated_at", "category_id", "title", "slug", "short_description", "description", "learning_objectives", "curriculum", "prerequisites", "difficulty_level", "default_duration_hours", "default_fee"], form);
}

export async function setAcademyCourseStatusAction(_previous: AcademyActionState, form: FormData): Promise<AcademyActionState> {
  return execute("academy.courses.manage", S.setAcademyCourseStatus, ["id", "expected_updated_at", "status"], form);
}

export async function createAcademyCohortAction(_previous: AcademyActionState, form: FormData): Promise<AcademyActionState> {
  return execute("academy.cohorts.manage", S.createAcademyCohort, ["course_id", "cohort_reference", "name", "delivery_mode", "audience_type", "start_date", "end_date", "registration_opens_at", "registration_closes_at", "schedule", "venue", "capacity", "fee", "instalments_allowed", "minimum_initial_payment", "payment_deadline", "reservation_duration_hours"], form);
}

export async function updateAcademyCohortAction(_previous: AcademyActionState, form: FormData): Promise<AcademyActionState> {
  return execute("academy.cohorts.manage", S.updateAcademyCohort, ["id", "expected_updated_at", "name", "delivery_mode", "audience_type", "start_date", "end_date", "registration_opens_at", "registration_closes_at", "schedule", "venue", "capacity", "fee", "instalments_allowed", "minimum_initial_payment", "payment_deadline", "reservation_duration_hours"], form);
}

export async function setAcademyCohortStatusAction(_previous: AcademyActionState, form: FormData): Promise<AcademyActionState> {
  return execute("academy.cohorts.manage", S.setAcademyCohortStatus, ["id", "expected_updated_at", "status", "cancellation_reason"], form);
}

export async function createAcademyParticipantAction(_previous: AcademyActionState, form: FormData): Promise<AcademyActionState> {
  return execute("academy.enrollments.manage", S.createAcademyParticipant, ["customer_id", "individual_customer_id", "participant_type", "participant_name", "age_group", "guardian_relationship"], form);
}

export async function updateAcademyParticipantAction(_previous: AcademyActionState, form: FormData): Promise<AcademyActionState> {
  return execute("academy.enrollments.manage", S.updateAcademyParticipant, ["id", "expected_updated_at", "participant_name", "age_group", "guardian_relationship"], form);
}

export async function setAcademyParticipantActiveAction(_previous: AcademyActionState, form: FormData): Promise<AcademyActionState> {
  return execute("academy.enrollments.manage", S.setAcademyParticipantActive, ["id", "expected_updated_at", "is_active", "reason"], form);
}

export async function createAcademyRegistrationAction(_previous: AcademyActionState, form: FormData): Promise<AcademyActionState> {
  return execute("academy.registrations.create", S.createAcademyRegistration, ["cohort_id", "registration_type", "full_name", "organisation_name", "participant_name", "age_group", "guardian_relationship", "privacy_version", "privacy_at", "consent_version", "consent_at", "consent_name", "source", "group_id", "submission_id", "email", "phone"], form);
}

export async function linkAcademyRegistrationCustomerAction(_previous: AcademyActionState, form: FormData): Promise<AcademyActionState> {
  return execute("academy.registrations.review", S.linkAcademyRegistrationCustomer, ["id", "expected_updated_at", "customer_id", "request_id"], form);
}

export async function linkAcademyRegistrationParticipantAction(_previous: AcademyActionState, form: FormData): Promise<AcademyActionState> {
  return execute("academy.registrations.review", S.linkAcademyRegistrationParticipant, ["id", "expected_updated_at", "participant_id"], form);
}

export async function transitionAcademyRegistrationAction(_previous: AcademyActionState, form: FormData): Promise<AcademyActionState> {
  return execute("academy.registrations.review", S.transitionAcademyRegistration, ["id", "expected_updated_at", "status", "notes"], form);
}
