import type {
  StaffRole,
  StaffPermission,
} from "./types";

export const ROLE_LABELS: Record<StaffRole, string> = {
  super_admin: "Super Administrator",
  academy_manager: "Academy Manager",
  services_manager: "Services Manager",
  expert_coordinator: "Expert Coordinator",
  content_manager: "Content Manager",
  finance_officer: "Finance Officer",
};

export const ROLE_PERMISSIONS: Record<
  StaffRole,
  StaffPermission[]
> = {
  super_admin: [
    "academy.courses.view",
    "academy.cohorts.view",
    "academy.enrollments.view",
    "academy.payments.view",
    "academy.payments.record",
    "academy.courses.manage",
    "academy.courses.publish",
    "academy.cohorts.manage",
    "academy.registrations.view",
    "academy.registrations.create",
    "academy.registrations.review",
    "academy.enrollments.manage",
    "academy.payments.verify",
    "academy.courses.archive",
    "academy.fees.manage",

    "dashboard.access",
    "staff.manage",
    "academy.manage",
    "services.manage",
    "it_solutions.manage",
    "experts.manage",
    "content.manage",
    "finance.manage",
    "audit.view",
    "settings.manage",
    "customers.view",
    "customers.create",
    "customers.update",
    "customers.archive",
    "customers.merge",
    "customers.departments.manage",
    "enquiries.view",
    "enquiries.create",
    "enquiries.manage",
    "enquiries.assign",
  ],

  academy_manager: [
    "academy.courses.view",
    "academy.cohorts.view",
    "academy.enrollments.view",
    "academy.payments.view",
    "academy.payments.record",
    "academy.courses.manage",
    "academy.courses.publish",
    "academy.cohorts.manage",
    "academy.registrations.view",
    "academy.registrations.create",
    "academy.registrations.review",
    "academy.enrollments.manage",

    "dashboard.access",
    "academy.manage",
    "customers.view",
    "customers.create",
    "enquiries.view",
    "enquiries.create",
    "enquiries.manage",
  ],

  services_manager: [
    "dashboard.access",
    "services.manage",
    "it_solutions.manage",
    "customers.view",
    "customers.create",
    "enquiries.view",
    "enquiries.create",
    "enquiries.manage",
  ],

  expert_coordinator: [
    "dashboard.access",
    "experts.manage",
    "customers.view",
    "customers.create",
    "enquiries.view",
    "enquiries.create",
    "enquiries.manage",
  ],

  content_manager: [
    "dashboard.access",
    "content.manage",
  ],

  finance_officer: [
    "academy.courses.view",
    "academy.cohorts.view",
    "academy.enrollments.view",
    "academy.payments.view",
    "academy.payments.record",
    "academy.payments.verify",

    "dashboard.access",
    "finance.manage",
    "customers.view",
    "enquiries.view",
    "enquiries.create",
    "enquiries.manage",
  ],
};

export function hasPermission(
  roles: StaffRole[],
  permission: StaffPermission
): boolean {
  return roles.some((role) =>
    ROLE_PERMISSIONS[role].includes(permission)
  );
}

export function hasRole(
  roles: StaffRole[],
  requiredRole: StaffRole
): boolean {
  return roles.includes(requiredRole);
}
