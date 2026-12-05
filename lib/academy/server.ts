import "server-only";
import { requirePermission } from "@/lib/auth/server";
import { callRpc, rpcArgs } from "@/lib/customers/rpc";
import * as V from "./validation";
import * as C from "./constants";

export async function createAcademyCategory(input: unknown): Promise<string> {
  const v = V.inputRecord(input);
  const args = {
    name: V.text(v.name, "name", 120, true),
    slug: V.slug(v.slug, "slug", 2, 160, false),
    description: V.text(v.description, "description", 2000),
    display_order: V.integer(v.display_order, "display_order", 0),
  };
  return callRpc<string>("academy.courses.manage", "create_academy_category", rpcArgs(args));
}

export async function updateAcademyCategory(input: unknown): Promise<string> {
  const v = V.inputRecord(input);
  const args = {
    id: V.uuid(v.id, "id"),
    expected_updated_at: V.timestamp(v.expected_updated_at, "expected_updated_at"),
    name: V.text(v.name, "name", 120, true),
    slug: V.slug(v.slug, "slug", 2, 160, false),
    description: V.text(v.description, "description", 2000),
    display_order: V.integer(v.display_order, "display_order", 0),
  };
  return callRpc<string>("academy.courses.manage", "update_academy_category", rpcArgs(args));
}

export async function setAcademyCategoryActive(input: unknown): Promise<string> {
  const v = V.inputRecord(input);
  const args = {
    id: V.uuid(v.id, "id"),
    expected_updated_at: V.timestamp(v.expected_updated_at, "expected_updated_at"),
    is_active: V.boolean(v.is_active, "is_active"),
  };
  return callRpc<string>("academy.courses.manage", "set_academy_category_active", rpcArgs(args));
}

export async function createAcademyCourse(input: unknown): Promise<string> {
  const v = V.inputRecord(input);
  const args = {
    category_id: V.uuid(v.category_id, "category_id"),
    title: V.text(v.title, "title", 200, true),
    slug: V.slug(v.slug, "slug", 3, 200, false),
    short_description: V.text(v.short_description, "short_description", 500, true),
    description: V.text(v.description, "description", 20000, true),
    learning_objectives: V.objectives(v.learning_objectives),
    curriculum: V.curriculum(v.curriculum),
    prerequisites: V.text(v.prerequisites, "prerequisites", 5000),
    difficulty_level: V.choice(v.difficulty_level, "difficulty_level", C.DIFFICULTY_LEVELS),
    default_duration_hours: v.default_duration_hours == null || v.default_duration_hours === "" ? null : V.integer(v.default_duration_hours, "default_duration_hours", 1),
    default_fee: v.default_fee == null || v.default_fee === "" ? null : V.money(v.default_fee, "default_fee"),
  };
  return callRpc<string>("academy.courses.manage", "create_academy_course", rpcArgs(args));
}

export async function updateAcademyCourse(input: unknown): Promise<string> {
  const v = V.inputRecord(input);
  const args = {
    id: V.uuid(v.id, "id"),
    expected_updated_at: V.timestamp(v.expected_updated_at, "expected_updated_at"),
    category_id: V.uuid(v.category_id, "category_id"),
    title: V.text(v.title, "title", 200, true),
    slug: V.slug(v.slug, "slug", 3, 200, false),
    short_description: V.text(v.short_description, "short_description", 500, true),
    description: V.text(v.description, "description", 20000, true),
    learning_objectives: V.objectives(v.learning_objectives),
    curriculum: V.curriculum(v.curriculum),
    prerequisites: V.text(v.prerequisites, "prerequisites", 5000),
    difficulty_level: V.choice(v.difficulty_level, "difficulty_level", C.DIFFICULTY_LEVELS),
    default_duration_hours: v.default_duration_hours == null || v.default_duration_hours === "" ? null : V.integer(v.default_duration_hours, "default_duration_hours", 1),
    default_fee: v.default_fee == null || v.default_fee === "" ? null : V.money(v.default_fee, "default_fee"),
  };
  return callRpc<string>("academy.courses.manage", "update_academy_course", rpcArgs(args));
}

export async function setAcademyCourseStatus(input: unknown): Promise<string> {
  const v = V.inputRecord(input);
  const args = {
    id: V.uuid(v.id, "id"),
    expected_updated_at: V.timestamp(v.expected_updated_at, "expected_updated_at"),
    status: V.choice(v.status, "status", C.COURSE_STATUSES),
  };
  // The database also requires courses.manage for every status transition.
  await requirePermission("academy.courses.manage");
  return callRpc<string>(args.status === "archived" ? "academy.courses.archive" : "academy.courses.publish", "set_academy_course_status", rpcArgs(args));
}

export async function createAcademyCohort(input: unknown): Promise<string> {
  const v = V.inputRecord(input);
  const args = {
    course_id: V.uuid(v.course_id, "course_id"),
    cohort_reference: V.slug(v.cohort_reference, "cohort_reference", 3, 60, true),
    name: V.text(v.name, "name", 200, true),
    delivery_mode: V.choice(v.delivery_mode, "delivery_mode", C.DELIVERY_MODES),
    audience_type: V.choice(v.audience_type, "audience_type", C.AUDIENCE_TYPES),
    start_date: V.date(v.start_date, "start_date"),
    end_date: V.date(v.end_date, "end_date"),
    registration_opens_at: V.optionalTimestamp(v.registration_opens_at, "registration_opens_at"),
    registration_closes_at: V.optionalTimestamp(v.registration_closes_at, "registration_closes_at"),
    schedule: V.text(v.schedule, "schedule", 5000),
    venue: V.text(v.venue, "venue", 1000),
    capacity: V.integer(v.capacity, "capacity", 1),
    fee: V.money(v.fee, "fee"),
    instalments_allowed: V.boolean(v.instalments_allowed, "instalments_allowed"),
    minimum_initial_payment: V.money(v.minimum_initial_payment, "minimum_initial_payment"),
    payment_deadline: V.optionalTimestamp(v.payment_deadline, "payment_deadline"),
    reservation_duration_hours: V.integer(v.reservation_duration_hours, "reservation_duration_hours", 1),
  };
  return callRpc<string>("academy.cohorts.manage", "create_academy_cohort", rpcArgs(args));
}

export async function updateAcademyCohort(input: unknown): Promise<string> {
  const v = V.inputRecord(input);
  const args = {
    id: V.uuid(v.id, "id"),
    expected_updated_at: V.timestamp(v.expected_updated_at, "expected_updated_at"),
    name: V.text(v.name, "name", 200, true),
    delivery_mode: V.choice(v.delivery_mode, "delivery_mode", C.DELIVERY_MODES),
    audience_type: V.choice(v.audience_type, "audience_type", C.AUDIENCE_TYPES),
    start_date: V.date(v.start_date, "start_date"),
    end_date: V.date(v.end_date, "end_date"),
    registration_opens_at: V.optionalTimestamp(v.registration_opens_at, "registration_opens_at"),
    registration_closes_at: V.optionalTimestamp(v.registration_closes_at, "registration_closes_at"),
    schedule: V.text(v.schedule, "schedule", 5000),
    venue: V.text(v.venue, "venue", 1000),
    capacity: V.integer(v.capacity, "capacity", 1),
    fee: V.money(v.fee, "fee"),
    instalments_allowed: V.boolean(v.instalments_allowed, "instalments_allowed"),
    minimum_initial_payment: V.money(v.minimum_initial_payment, "minimum_initial_payment"),
    payment_deadline: V.optionalTimestamp(v.payment_deadline, "payment_deadline"),
    reservation_duration_hours: V.integer(v.reservation_duration_hours, "reservation_duration_hours", 1),
  };
  return callRpc<string>("academy.cohorts.manage", "update_academy_cohort", rpcArgs(args));
}

export async function setAcademyCohortStatus(input: unknown): Promise<string> {
  const v = V.inputRecord(input);
  const args = {
    id: V.uuid(v.id, "id"),
    expected_updated_at: V.timestamp(v.expected_updated_at, "expected_updated_at"),
    status: V.choice(v.status, "status", C.COHORT_STATUSES),
    cancellation_reason: V.text(v.cancellation_reason, "cancellation_reason", 2000),
  };
  return callRpc<string>("academy.cohorts.manage", "set_academy_cohort_status", rpcArgs(args));
}

export async function createAcademyParticipant(input: unknown): Promise<string> {
  const v = V.inputRecord(input);
  const args = {
    customer_id: V.uuid(v.customer_id, "customer_id"),
    individual_customer_id: V.optionalUuid(v.individual_customer_id, "individual_customer_id"),
    participant_type: V.choice(v.participant_type, "participant_type", C.PARTICIPANT_TYPES),
    participant_name: V.text(v.participant_name, "participant_name", 150),
    age_group: V.choice(v.age_group, "age_group", C.AGE_GROUPS),
    guardian_relationship: V.text(v.guardian_relationship, "guardian_relationship", 100),
  };
  return callRpc<string>("academy.enrollments.manage", "create_academy_participant", rpcArgs(args));
}

export async function updateAcademyParticipant(input: unknown): Promise<string> {
  const v = V.inputRecord(input);
  const args = {
    id: V.uuid(v.id, "id"),
    expected_updated_at: V.timestamp(v.expected_updated_at, "expected_updated_at"),
    participant_name: V.text(v.participant_name, "participant_name", 150),
    age_group: V.choice(v.age_group, "age_group", C.AGE_GROUPS),
    guardian_relationship: V.text(v.guardian_relationship, "guardian_relationship", 100),
  };
  return callRpc<string>("academy.enrollments.manage", "update_academy_participant", rpcArgs(args));
}

export async function setAcademyParticipantActive(input: unknown): Promise<string> {
  const v = V.inputRecord(input);
  const args = {
    id: V.uuid(v.id, "id"),
    expected_updated_at: V.timestamp(v.expected_updated_at, "expected_updated_at"),
    is_active: V.boolean(v.is_active, "is_active"),
    reason: V.text(v.reason, "reason", 2000),
  };
  return callRpc<string>("academy.enrollments.manage", "set_academy_participant_active", rpcArgs(args));
}

export async function createAcademyRegistration(input: unknown): Promise<string> {
  const v = V.inputRecord(input);
  const contact = V.contact(v);
  const args = {
    cohort_id: V.uuid(v.cohort_id, "cohort_id"),
    registration_type: V.choice(v.registration_type, "registration_type", C.PARTICIPANT_TYPES),
    full_name: V.text(v.full_name, "full_name", 150, true),
    organisation_name: V.text(v.organisation_name, "organisation_name", 200),
    email: contact.email,
    phone: contact.phone,
    participant_name: V.text(v.participant_name, "participant_name", 150),
    age_group: V.choice(v.age_group, "age_group", C.AGE_GROUPS),
    guardian_relationship: V.text(v.guardian_relationship, "guardian_relationship", 100),
    privacy_version: V.text(v.privacy_version, "privacy_version", 100, true),
    privacy_at: V.timestamp(v.privacy_at, "privacy_at"),
    consent_version: V.text(v.consent_version, "consent_version", 100),
    consent_at: V.optionalTimestamp(v.consent_at, "consent_at"),
    consent_name: V.text(v.consent_name, "consent_name", 150),
    source: V.choice(v.source, "source", C.STAFF_REGISTRATION_SOURCES),
    group_id: V.optionalUuid(v.group_id, "group_id"),
    submission_id: V.optionalUuid(v.submission_id, "submission_id"),
  };
  return callRpc<string>("academy.registrations.create", "create_academy_registration", rpcArgs(args));
}

export async function linkAcademyRegistrationCustomer(input: unknown): Promise<string> {
  const v = V.inputRecord(input);
  const args = {
    id: V.uuid(v.id, "id"),
    expected_updated_at: V.timestamp(v.expected_updated_at, "expected_updated_at"),
    customer_id: V.optionalUuid(v.customer_id, "customer_id"),
    request_id: V.optionalUuid(v.request_id, "request_id"),
  };
  return callRpc<string>("academy.registrations.review", "link_academy_registration_customer", rpcArgs(args));
}

export async function linkAcademyRegistrationParticipant(input: unknown): Promise<string> {
  const v = V.inputRecord(input);
  const args = {
    id: V.uuid(v.id, "id"),
    expected_updated_at: V.timestamp(v.expected_updated_at, "expected_updated_at"),
    participant_id: V.uuid(v.participant_id, "participant_id"),
  };
  return callRpc<string>("academy.registrations.review", "link_academy_registration_participant", rpcArgs(args));
}

export async function transitionAcademyRegistration(input: unknown): Promise<string> {
  const v = V.inputRecord(input);
  const args = {
    id: V.uuid(v.id, "id"),
    expected_updated_at: V.timestamp(v.expected_updated_at, "expected_updated_at"),
    status: V.choice(v.status, "status", C.REGISTRATION_TRANSITIONS),
    notes: V.text(v.notes, "notes", 2000),
  };
  return callRpc<string>("academy.registrations.review", "transition_academy_registration", rpcArgs(args));
}
