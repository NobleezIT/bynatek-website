import "server-only";
import { callRpc, rpcArgs } from "@/lib/customers/rpc";
import { InputValidationError } from "@/lib/customers/validation";
import * as V from "./validation";
function positive(value: unknown, field: string): string {
  const amount = V.money(value, field);
  if (Number(amount) <= 0) throw new InputValidationError(field, "Amount must be positive.");
  return amount;
}
function allocations(value: unknown) {
  if (!Array.isArray(value) || value.length > 1000) throw new InputValidationError("allocations", "Expected an allocation array of at most 1000 entries.");
  const seen = new Set<string>();
  return value.map(item => {
    const v = V.inputRecord(item);
    const id = V.uuid(v.allocation_id, "allocation_id");
    if (seen.has(id.toLowerCase())) throw new InputValidationError("allocations", "Duplicate allocation.");
    seen.add(id.toLowerCase());
    return { allocation_id: id, amount: positive(v.amount, "amount") };
  });
}

export async function createAcademyEnrollment(input: unknown): Promise<string> {
  const v = V.inputRecord(input);
  return callRpc<string>("academy.enrollments.manage", "create_academy_enrollment", rpcArgs({
    registration_id: V.uuid(v.registration_id, "registration_id"),
    discount_amount: V.money(v.discount_amount, "discount_amount"),
    discount_reason: V.text(v.discount_reason, "discount_reason", 2000),
    instalments_allowed: V.boolean(v.instalments_allowed, "instalments_allowed"),
    required_initial_payment: v.required_initial_payment == null || v.required_initial_payment === "" ? null : V.money(v.required_initial_payment, "required_initial_payment"),
  }));
}

export async function reserveAcademyEnrollment(input: unknown): Promise<string> {
  const v = V.inputRecord(input);
  return callRpc<string>("academy.enrollments.manage", "reserve_academy_enrollment", rpcArgs({
    id: V.uuid(v.id, "id"),
    expected_updated_at: V.timestamp(v.expected_updated_at, "expected_updated_at"),
  }));
}

export async function releaseAcademyReservation(input: unknown): Promise<string> {
  const v = V.inputRecord(input);
  return callRpc<string>("academy.enrollments.manage", "release_academy_reservation", rpcArgs({
    id: V.uuid(v.id, "id"),
    expected_updated_at: V.timestamp(v.expected_updated_at, "expected_updated_at"),
    reason: V.text(v.reason, "reason", 2000, true),
  }));
}

export async function transitionAcademyEnrollment(input: unknown): Promise<string> {
  const v = V.inputRecord(input);
  return callRpc<string>("academy.enrollments.manage", "transition_academy_enrollment", rpcArgs({
    id: V.uuid(v.id, "id"),
    expected_updated_at: V.timestamp(v.expected_updated_at, "expected_updated_at"),
    status: V.choice(v.status, "status", ["confirmed", "in_progress", "completed", "withdrawn", "cancelled"] as const),
    reason: V.text(v.reason, "reason", 2000),
  }));
}

export async function recordAcademyPayment(input: unknown): Promise<string> {
  const v = V.inputRecord(input);
  return callRpc<string>("academy.payments.record", "record_academy_payment", rpcArgs({
    submission_id: V.uuid(v.submission_id, "submission_id"),
    customer_id: V.uuid(v.customer_id, "customer_id"),
    amount: positive(v.amount, "amount"),
    method: V.choice(v.method, "method", ["bank_transfer", "cash", "pos", "other"] as const),
    transaction_reference: V.text(v.transaction_reference, "transaction_reference", 2000),
    payment_date: V.date(V.text(v.payment_date, "payment_date", 10, true), "payment_date"),
    notes: V.text(v.notes, "notes", 2000),
  }));
}

export async function verifyAcademyPayment(input: unknown): Promise<string> {
  const v = V.inputRecord(input);
  return callRpc<string>("academy.payments.verify", "verify_academy_payment", rpcArgs({
    id: V.uuid(v.id, "id"),
    expected_updated_at: V.timestamp(v.expected_updated_at, "expected_updated_at"),
    status: V.choice(v.status, "status", ["verified", "rejected"] as const),
    notes: V.text(v.notes, "notes", 2000, true),
  }));
}

export async function confirmAndAllocateAcademyPayment(input: unknown): Promise<string> {
  const v = V.inputRecord(input);
  return callRpc<string>("academy.payments.verify", "confirm_and_allocate_academy_payment", rpcArgs({
    submission_id: V.uuid(v.submission_id, "submission_id"),
    payment_id: V.uuid(v.id, "id"),
    expected_updated_at: V.timestamp(v.expected_updated_at, "expected_updated_at"),
    registration_id: V.uuid(v.registration_id, "registration_id"),
    amount: positive(v.amount, "amount"),
    verification_notes: V.text(v.notes, "notes", 2000, true),
  }), true);
}

export async function allocateAcademyPayment(input: unknown): Promise<string> {
  const v = V.inputRecord(input);
  return callRpc<string>("academy.payments.verify", "allocate_academy_payment", rpcArgs({
    submission_id: V.uuid(v.submission_id, "submission_id"),
    payment_id: V.uuid(v.payment_id, "payment_id"),
    enrollment_id: V.uuid(v.enrollment_id, "enrollment_id"),
    amount: positive(v.amount, "amount"),
    notes: V.text(v.notes, "notes", 2000),
  }));
}

export async function reverseAcademyPayment(input: unknown): Promise<string> {
  const v = V.inputRecord(input);
  return callRpc<string>("academy.fees.manage", "reverse_academy_payment", rpcArgs({
    submission_id: V.uuid(v.submission_id, "submission_id"),
    payment_id: V.uuid(v.payment_id, "payment_id"),
    amount: positive(v.amount, "amount"),
    reason: V.text(v.reason, "reason", 2000, true),
    allocations: allocations(v.allocations),
  }), true);
}

export type AcademyPaymentBalance = { payment_id: string; verification_status: string; net_payment: string; net_allocated: string; available_balance: string };
export async function getAcademyPaymentBalance(id: unknown): Promise<AcademyPaymentBalance> {
  return callRpc<AcademyPaymentBalance>("academy.payments.view", "get_academy_payment_balance", { p_id: V.uuid(id, "id") });
}

export type AcademyEnrollmentFinancialSummary = { enrollment_id: string; agreed_fee: string; net_paid: string; outstanding_balance: string; required_initial_payment: string; initial_payment_shortfall: string };
export async function getAcademyEnrollmentFinancialSummary(id: unknown): Promise<AcademyEnrollmentFinancialSummary> {
  return callRpc<AcademyEnrollmentFinancialSummary>("academy.enrollments.view", "get_academy_enrollment_financial_summary", { p_id: V.uuid(id, "id") });
}
