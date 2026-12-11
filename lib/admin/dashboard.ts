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
    description: "Non-archived customers within your access scope",
    icon: "customers",
    permission: "customers.view",
  },
  {
    title: "Active Courses",
    description: "Course totals not yet connected",
    icon: "academy",
    permission: "academy.courses.view",
  },
  {
    title: "Service Requests",
    description: "Professional Services request totals not yet connected",
    icon: "services",
    permission: "services.requests.view",
  },
  {
    title: "IT Support Requests",
    description: "IT Solutions request totals not yet connected",
    icon: "it-solutions",
    permission: "services.requests.view",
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
