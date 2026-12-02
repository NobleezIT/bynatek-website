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
