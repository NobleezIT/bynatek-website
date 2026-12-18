export const STAFF_ROLES = [
  "super_admin",
  "academy_manager",
  "services_manager",
  "expert_coordinator",
  "content_manager",
  "finance_officer",
] as const;

export type StaffRole = (typeof STAFF_ROLES)[number];

export type StaffPermission =
  | "dashboard.access"
  | "staff.manage"
  | "academy.manage"
  | "academy.certificates.manage"
  | "academy.courses.view"
  | "academy.cohorts.view"
  | "academy.enrollments.view"
  | "academy.payments.view"
  | "academy.payments.record"
  | "academy.courses.manage"
  | "academy.courses.publish"
  | "academy.cohorts.manage"
  | "academy.registrations.view"
  | "academy.registrations.create"
  | "academy.registrations.review"
  | "academy.enrollments.manage"
  | "academy.payments.verify"
  | "academy.courses.archive"
  | "academy.fees.manage"
  | "services.catalog.manage"
  | "services.requests.view"
  | "services.requests.manage"
  | "services.quotations.manage"
  | "services.delivery.manage"
  | "services.finance.view"
  | "services.payments.record"
  | "services.payments.verify"
  | "services.payments.allocate"
  | "services.payments.reverse"
  | "services.requests.reopen"
  | "services.manage"
  | "it_solutions.manage"
  | "experts.manage"
  | "content.manage"
  | "finance.manage"
  | "audit.view"
  | "settings.manage"
  | "customers.view"
  | "customers.create"
  | "customers.update"
  | "customers.archive"
  | "customers.merge"
  | "customers.departments.manage"
  | "enquiries.view"
  | "enquiries.create"
  | "enquiries.manage"
  | "enquiries.assign";

export type AuthenticatedStaff = {
  id: string;
  email: string;
  fullName: string;
  roles: StaffRole[];
};
