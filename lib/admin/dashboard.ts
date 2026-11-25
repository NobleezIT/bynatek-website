
import type { StaffPermission } from "@/lib/auth/types";

export type DashboardMetric = {
  title: string;
  description: string;
  icon:
    | "customers"
    | "academy"
    | "services"
    | "it-solutions"
    | "experts"
    | "finance"
    | "resources"
    | "staff";
  permission: StaffPermission;
};

export const DASHBOARD_METRICS: DashboardMetric[] = [
  {
    title: "Total Customers",
    description: "Customer management pending",
    icon: "customers",
    permission: "staff.manage",
  },
  {
    title: "Active Courses",
    description: "Academy module pending",
    icon: "academy",
    permission: "academy.manage",
  },
  {
    title: "Service Requests",
    description: "Professional services module pending",
    icon: "services",
    permission: "services.manage",
  },
  {
    title: "IT Support Requests",
    description: "IT solutions module pending",
    icon: "it-solutions",
    permission: "it_solutions.manage",
  },
  {
    title: "Expert Requests",
    description: "Expert matching module pending",
    icon: "experts",
    permission: "experts.manage",
  },
  {
    title: "Pending Payments",
    description: "Financial management pending",
    icon: "finance",
    permission: "finance.manage",
  },
  {
    title: "Published Resources",
    description: "Content management pending",
    icon: "resources",
    permission: "content.manage",
  },
  {
    title: "Staff Members",
    description: "Staff management interface pending",
    icon: "staff",
    permission: "staff.manage",
  },
];
