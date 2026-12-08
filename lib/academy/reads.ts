import "server-only";
import { callRpc, rpcArgs } from "@/lib/customers/rpc";
import { integer, optionalUuid } from "./validation";
import { InputValidationError } from "@/lib/customers/validation";
export interface AcademyReadOptions { id?: string; limit?: number; offset?: number }
function args(options: AcademyReadOptions) {
  const limit = integer(options.limit ?? 25, "limit", 1);
  if (limit > 100) throw new InputValidationError("limit", "Maximum page size is 100.");
  return rpcArgs({ id: optionalUuid(options.id, "id"), limit, offset: integer(options.offset ?? 0, "offset") });
}
export interface AcademyCategoriesRow {
  id: string;
  name: string;
  slug: string;
  description: string | null;
  display_order: number;
  is_active: boolean;
  created_at: string;
  updated_at: string;
}
export async function listAcademyCategories(options: AcademyReadOptions = {}): Promise<AcademyCategoriesRow[]> {
  return callRpc<AcademyCategoriesRow[]>("academy.courses.view", "list_academy_categories", args(options));
}
export interface AcademyCoursesRow {
  category_name: string | null;

  id: string;
  category_id: string;
  title: string;
  slug: string;
  short_description: string;
  description: string;
  learning_objectives: string[];
  curriculum: unknown;
  prerequisites: string | null;
  difficulty_level: string;
  default_duration_hours: number | null;
  default_fee: string | null;
  currency: string;
  status: string;
  published_at: string | null;
  created_at: string;
  updated_at: string;
}
export async function listAcademyCourses(options: AcademyReadOptions = {}): Promise<AcademyCoursesRow[]> {
  return callRpc<AcademyCoursesRow[]>("academy.courses.view", "list_academy_courses", args(options));
}
export interface AcademyCohortsRow {
  course_title: string | null;

  id: string;
  course_id: string;
  cohort_reference: string;
  name: string;
  delivery_mode: string;
  audience_type: string;
  start_date: string | null;
  end_date: string | null;
  registration_opens_at: string | null;
  registration_closes_at: string | null;
  schedule: string | null;
  venue: string | null;
  capacity: number;
  reservation_duration_hours: number;
  fee: string;
  currency: string;
  instalments_allowed: boolean;
  minimum_initial_payment: string;
  payment_deadline: string | null;
  status: string;
  created_at: string;
  updated_at: string;
}
export async function listAcademyCohorts(options: AcademyReadOptions = {}): Promise<AcademyCohortsRow[]> {
  return callRpc<AcademyCohortsRow[]>("academy.cohorts.view", "list_academy_cohorts", args(options));
}
export interface AcademyParticipantsRow {
  customer_name: string | null;
  customer_reference: string | null;
  learner_name: string | null;

  id: string;
  participant_reference: string;
  customer_id: string;
  individual_customer_id: string | null;
  participant_type: string;
  participant_name: string | null;
  age_group: string;
  guardian_relationship: string | null;
  is_active: boolean;
  created_at: string;
  updated_at: string;
}
export async function listAcademyParticipants(options: AcademyReadOptions = {}): Promise<AcademyParticipantsRow[]> {
  return callRpc<AcademyParticipantsRow[]>("academy.manage", "list_academy_participants", args(options));
}
export interface AcademyRegistrationsRow {
  cohort_name: string | null;
  course_title: string | null;
  customer_name: string | null;
  customer_reference: string | null;
  linked_participant_reference: string | null;

  id: string;
  registration_reference: string;
  group_registration_id: string | null;
  cohort_id: string;
  customer_id: string | null;
  customer_registration_request_id: string | null;
  participant_id: string | null;
  registration_type: string;
  submitted_full_name: string;
  submitted_organisation_name: string | null;
  submitted_email: string | null;
  submitted_phone: string | null;
  submitted_participant_name: string | null;
  submitted_age_group: string;
  submitted_guardian_relationship: string | null;
  privacy_notice_version: string;
  privacy_acknowledged_at: string;
  guardian_consent_version: string | null;
  guardian_consent_at: string | null;
  consent_given_by_name: string | null;
  source: string;
  status: string;
  reviewed_at: string | null;
  review_notes: string | null;
  cancelled_at: string | null;
  cancellation_reason: string | null;
  created_at: string;
  updated_at: string;
}
export async function listAcademyRegistrations(options: AcademyReadOptions = {}): Promise<AcademyRegistrationsRow[]> {
  return callRpc<AcademyRegistrationsRow[]>("academy.registrations.view", "list_academy_registrations", args(options));
}
export interface AcademyEnrollmentsRow {
  cohort_name: string | null;
  course_title: string | null;
  customer_name: string | null;
  customer_reference: string | null;
  learner_name: string | null;

  registration_id: string;
  reserved_at: string | null;
  reservation_expires_at: string | null;
  reservation_released_at: string | null;
  id: string;
  enrollment_reference: string;
  cohort_id: string;
  customer_id: string;
  original_fee: string;
  discount_amount: string;
  agreed_fee: string;
  currency: string;
  instalments_allowed: boolean;
  required_initial_payment: string;
  payment_deadline: string | null;
  status: string;
  created_at: string;
  updated_at: string;
}
export async function listAcademyEnrollments(options: AcademyReadOptions = {}): Promise<AcademyEnrollmentsRow[]> {
  return callRpc<AcademyEnrollmentsRow[]>("academy.enrollments.view", "list_academy_enrollments", args(options));
}
export interface AcademyPaymentsRow {
  customer_name: string | null;
  customer_reference: string | null;
  original_payment_reference: string | null;

  id: string;
  payment_reference: string;
  customer_id: string;
  transaction_type: string;
  original_payment_id: string | null;
  amount: string;
  currency: string;
  payment_method: string;
  transaction_reference: string | null;
  payment_date: string;
  verification_status: string;
  verified_at: string | null;
  created_at: string;
  updated_at: string;
}
export async function listAcademyPayments(options: AcademyReadOptions = {}): Promise<AcademyPaymentsRow[]> {
  return callRpc<AcademyPaymentsRow[]>("academy.payments.view", "list_academy_payments", args(options));
}
export interface AcademyAllocationsRow {
  payment_reference: string | null;
  transaction_reference: string | null;
  enrollment_reference: string | null;
  cohort_name: string | null;
  course_title: string | null;
  customer_name: string | null;
  learner_name: string | null;
  currency: string | null;

  id: string;
  payment_id: string;
  enrollment_id: string;
  allocation_type: string;
  original_allocation_id: string | null;
  allocated_amount: string;
  created_at: string;
}
export async function listAcademyAllocations(options: AcademyReadOptions = {}): Promise<AcademyAllocationsRow[]> {
  return callRpc<AcademyAllocationsRow[]>("academy.payments.view", "list_academy_allocations", args(options));
}
