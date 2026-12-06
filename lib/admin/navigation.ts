import type {
  StaffRole,
  StaffPermission,
} from "@/lib/auth/types";

import { hasPermission } from "@/lib/auth/permissions";

export type AdminNavigationIcon =
  | "dashboard"
  | "customers"
  | "academy"
  | "services"
  | "it-solutions"
  | "experts"
  | "finance"
  | "resources"
  | "staff"
  | "audit"
  | "settings";

export type AdminNavigationItem = {
  label: string;
  href: string;
  icon: AdminNavigationIcon;
  permission: StaffPermission;
  enabled: boolean;
};

export type AdminNavigationGroup = {
  label: string;
  items: AdminNavigationItem[];
};

export const ADMIN_NAVIGATION: AdminNavigationGroup[] = [
  {
    label: "Workspace",
    items: [
      {
        label: "Dashboard",
        href: "/admin",
        icon: "dashboard",
        permission: "dashboard.access",
        enabled: true,
      },
      {
        label: "Customers",
        href: "/admin/customers",
        icon: "customers",
        permission: "customers.view",
        enabled: true,
      },
      {
        label: "Academy",
        href: "/admin/academy",
        icon: "academy",
        permission: "academy.courses.view",
        enabled: true,
      },
      {
        label: "Professional Services",
        href: "/admin/services",
        icon: "services",
        permission: "services.manage",
        enabled: false,
      },
      {
        label: "IT Solutions",
        href: "/admin/it-solutions",
        icon: "it-solutions",
        permission: "it_solutions.manage",
        enabled: false,
      },
      {
        label: "Find an Expert",
        href: "/admin/experts",
        icon: "experts",
        permission: "experts.manage",
        enabled: false,
      },
      {
        label: "Finance",
        href: "/admin/finance",
        icon: "finance",
        permission: "finance.manage",
        enabled: false,
      },
      {
        label: "Resources",
        href: "/admin/resources",
        icon: "resources",
        permission: "content.manage",
        enabled: false,
      },
    ],
  },
  {
    label: "Administration",
    items: [
      {
        label: "Staff Management",
        href: "/admin/staff",
        icon: "staff",
        permission: "staff.manage",
        enabled: false,
      },
      {
        label: "Audit Logs",
        href: "/admin/audit-logs",
        icon: "audit",
        permission: "audit.view",
        enabled: false,
      },
      {
        label: "Settings",
        href: "/admin/settings",
        icon: "settings",
        permission: "settings.manage",
        enabled: false,
      },
    ],
  },
];

export function getAdminNavigation(
  roles: StaffRole[]
): AdminNavigationGroup[] {
  return ADMIN_NAVIGATION.map((group) => ({
    ...group,
    items: group.items.filter((item) =>
      hasPermission(roles, item.permission)
    ),
  })).filter((group) => group.items.length > 0);
}
