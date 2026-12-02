import {
  Users,
  GraduationCap,
  BriefcaseBusiness,
  Monitor,
  ContactRound,
  Wallet,
  Newspaper,
  ShieldCheck,
  ClipboardList,
  ArrowUpRight,
  CheckCircle2,
  type LucideIcon,
} from "lucide-react";

import Link from "next/link";
import { countCustomers } from "@/lib/customers/server";
import { CustomerOperationError } from "@/lib/customers/rpc";

import { requirePermission } from "@/lib/auth/server";

import {
  hasPermission,
  ROLE_LABELS,
} from "@/lib/auth/permissions";

import {
  DASHBOARD_METRICS,
  type DashboardMetric,
} from "@/lib/admin/dashboard";

import {
  getAdminNavigation,
} from "@/lib/admin/navigation";

import DashboardCard from "@/components/admin/DashboardCard";

const METRIC_ICONS: Record<
  DashboardMetric["icon"],
  LucideIcon
> = {
  customers: Users,
  academy: GraduationCap,
  services: BriefcaseBusiness,
  "it-solutions": Monitor,
  experts: ContactRound,
  finance: Wallet,
  resources: Newspaper,
  staff: ShieldCheck,
};

export default async function AdminDashboard() {
  const staff = await requirePermission(
    "dashboard.access"
  );

  const metrics = DASHBOARD_METRICS.filter(
    (metric) =>
      hasPermission(
        staff.roles,
        metric.permission
      )
  );

  let customerCount: number | string = "Unavailable";
  if (hasPermission(staff.roles, "customers.view")) {
    try { customerCount = await countCustomers(); }
    catch (error) { if (!(error instanceof CustomerOperationError)) throw error; }
  }

  const modules = getAdminNavigation(staff.roles)
    .flatMap((group) => group.items)
    .filter((item) => item.href !== "/admin");

  return (
    <main className="mx-auto max-w-[1600px] space-y-8">

      {/* Page heading */}
      <section>
        <h1 className="text-2xl font-bold text-primary sm:text-3xl">
          Dashboard Overview
        </h1>

        <p className="mt-2 text-sm text-slate-500">
          Welcome to the Bynatek administration portal.
        </p>
      </section>

      {/* Welcome banner */}
      <section className="overflow-hidden rounded-2xl bg-gradient-to-r from-primary to-navy p-6 text-white shadow-sm sm:p-8">

        <div className="flex flex-wrap items-center justify-between gap-6">

          <div>
            <p className="text-sm font-medium text-sky-200">
              BYNATEK DIGITAL LIMITED
            </p>

            <h2 className="mt-3 text-2xl font-bold sm:text-3xl">
              Welcome, {staff.fullName}
            </h2>

            <p className="mt-2 text-sm text-slate-200">
              Manage your assigned business operations
              from one central workspace.
            </p>

            <div className="mt-5 flex flex-wrap gap-2">

              {staff.roles.map((role) => (
                <span
                  key={role}
                  className="rounded-full bg-white/15 px-3 py-1.5 text-xs font-medium text-white"
                >
                  {ROLE_LABELS[role]}
                </span>
              ))}

            </div>
          </div>

          <div className="hidden rounded-2xl bg-white/10 p-5 sm:block">
            <ShieldCheck className="h-16 w-16 text-sky-200" />
          </div>

        </div>

      </section>

      {/* Statistics */}
      <section>

        <h2 className="mb-4 text-lg font-semibold text-primary">
          Business Overview
        </h2>

        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">

          {metrics.map((metric) => (
            <DashboardCard
              key={metric.icon}
              title={metric.title}
              value={metric.icon === "customers" ? customerCount : "—"}
              description={metric.description}
              icon={METRIC_ICONS[metric.icon]}
            />
          ))}

        </div>

      </section>

      {/* Activity and account */}
      <div className="grid grid-cols-1 gap-6 xl:grid-cols-3">

        {/* Recent activity */}
        <section className="rounded-xl border border-slate-200 bg-white p-6 shadow-sm xl:col-span-2">

          <h2 className="text-lg font-semibold text-primary">
            Recent Activity
          </h2>

          <p className="mt-1 text-sm text-slate-500">
            Operational updates and system activity.
          </p>

          <div className="flex min-h-48 flex-col items-center justify-center text-center">

            <div className="rounded-full bg-slate-100 p-4">
              <ClipboardList className="h-8 w-8 text-slate-400" />
            </div>

            <p className="mt-4 font-medium text-slate-600">
              Activity feed not connected
            </p>

            <p className="mt-2 max-w-sm text-sm text-slate-400">
              Recent activity will appear here as the
              business modules are implemented.
            </p>

          </div>

        </section>

        {/* Account information */}
        <section className="rounded-xl border border-slate-200 bg-white p-6 shadow-sm">

          <h2 className="text-lg font-semibold text-primary">
            Your Account
          </h2>

          <div className="mt-5 space-y-5">

            <div>
              <p className="text-xs font-medium uppercase tracking-wide text-slate-400">
                Full Name
              </p>

              <p className="mt-1 break-words text-sm font-medium text-slate-700">
                {staff.fullName}
              </p>
            </div>

            <div>
              <p className="text-xs font-medium uppercase tracking-wide text-slate-400">
                Email Address
              </p>

              <p className="mt-1 break-all text-sm font-medium text-slate-700">
                {staff.email}
              </p>
            </div>

            <div>
              <p className="text-xs font-medium uppercase tracking-wide text-slate-400">
                Account Status
              </p>

              <div className="mt-2 flex items-center gap-2 text-sm font-medium text-green-700">
                <CheckCircle2 className="h-4 w-4" />
                Active
              </div>
            </div>

            <div>
              <p className="text-xs font-medium uppercase tracking-wide text-slate-400">
                Assigned Roles
              </p>

              <div className="mt-2 flex flex-wrap gap-2">

                {staff.roles.map((role) => (
                  <span
                    key={role}
                    className="rounded-full bg-primary/10 px-3 py-1 text-xs font-medium text-primary"
                  >
                    {ROLE_LABELS[role]}
                  </span>
                ))}

              </div>
            </div>

          </div>

        </section>

      </div>

      {/* Module shortcuts */}
      <section className="rounded-xl border border-slate-200 bg-white p-6 shadow-sm">

        <h2 className="text-lg font-semibold text-primary">
          Management Modules
        </h2>

        <p className="mt-1 text-sm text-slate-500">
          Access the management tools available to your role.
        </p>

        <div className="mt-5 grid grid-cols-1 gap-3 sm:grid-cols-2 xl:grid-cols-3">

          {modules.map((module) =>
            module.enabled ? (
              <Link
                key={module.href}
                href={module.href}
                className="flex items-center justify-between gap-3 rounded-lg border border-slate-200 p-4 transition hover:border-secondary hover:bg-secondary/5"
              >
                <span className="text-sm font-medium text-primary">
                  {module.label}
                </span>

                <ArrowUpRight className="h-4 w-4 text-secondary" />
              </Link>
            ) : (
              <div
                key={module.href}
                aria-disabled="true"
                className="flex items-center justify-between gap-3 rounded-lg border border-slate-200 bg-slate-50 p-4"
              >
                <span className="text-sm font-medium text-slate-500">
                  {module.label}
                </span>

                <span className="shrink-0 rounded-full bg-slate-200 px-2.5 py-1 text-[10px] font-medium text-slate-500">
                  Coming Soon
                </span>
              </div>
            )
          )}

        </div>

      </section>

      <footer className="pb-2 text-center text-xs text-slate-400">
        Bynatek Digital Limited — Administration Portal
      </footer>

    </main>
  );
}
