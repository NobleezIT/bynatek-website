import Link from "next/link";
import { Layers, BookOpen, CalendarDays, Users, ClipboardList, GraduationCap, Wallet, Receipt, ArrowUpRight } from "lucide-react";
import { requirePermission } from "@/lib/auth/server";
import { hasPermission } from "@/lib/auth/permissions";
import type { StaffPermission } from "@/lib/auth/types";
import type { LucideIcon } from "lucide-react";

const sections: { slug: string; title: string; permission: StaffPermission; icon: LucideIcon; description: string }[] = [
  { slug: "categories", title: "Categories", permission: "academy.courses.view", icon: Layers, description: "Course classification" },
  { slug: "courses", title: "Courses", permission: "academy.courses.view", icon: BookOpen, description: "Training catalogue" },
  { slug: "cohorts", title: "Cohorts", permission: "academy.cohorts.view", icon: CalendarDays, description: "Training schedules" },
  { slug: "participants", title: "Participants", permission: "academy.manage", icon: Users, description: "Learner records" },
  { slug: "registrations", title: "Registrations", permission: "academy.registrations.view", icon: ClipboardList, description: "Application review" },
  { slug: "enrollments", title: "Enrolments", permission: "academy.enrollments.view", icon: GraduationCap, description: "Learner lifecycle" },
  { slug: "payments", title: "Payments", permission: "academy.payments.view", icon: Wallet, description: "Manual payment records" },
  { slug: "certificates", title: "Certificates", permission: "academy.certificates.manage", icon: GraduationCap, description: "Register, issue and verify Academy certificates" },
  { slug: "allocations", title: "Allocations", permission: "academy.payments.view", icon: Receipt, description: "Payment allocation records" },
];

export default async function AcademyPage() {
  const staff = await requirePermission("academy.courses.view");
  return <main className="mx-auto max-w-[1600px] space-y-6">
    <header className="rounded-2xl bg-gradient-to-r from-primary to-navy p-6 text-white shadow-sm sm:p-8">
      <p className="text-sm font-medium text-sky-200">BYNATEK DIGITAL LIMITED</p>
      <h1 className="mt-3 text-2xl font-bold sm:text-3xl">Academy Management</h1>
      <p className="mt-2 text-sm text-slate-200">Training programmes, learners and financial operations within your authorised scope.</p>
    </header>
    <section aria-labelledby="academy-sections">
      <h2 id="academy-sections" className="mb-4 text-lg font-semibold text-primary">Academy workspace</h2>
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-3">
        {sections.filter(section => hasPermission(staff.roles, section.permission)).map(({slug,title,icon: Icon,description}) => (
          <Link key={slug} href={`/admin/academy/${slug}`} className="rounded-xl border border-slate-200 bg-white p-5 shadow-sm transition hover:border-secondary focus-visible:outline-2 focus-visible:outline-secondary">
            <div className="flex items-center justify-between"><span className="rounded-xl bg-secondary/10 p-3 text-secondary"><Icon className="h-6 w-6" aria-hidden="true" /></span><ArrowUpRight className="h-4 w-4 text-secondary" aria-hidden="true" /></div>
            <h3 className="mt-4 font-semibold text-primary">{title}</h3><p className="mt-1 text-sm text-slate-500">{description}</p>
          </Link>
        ))}
      </div>
    </section>
    <p className="text-sm text-slate-500">Record browsing is available. Management forms will be introduced in the next implementation packages.</p>
  </main>;
}
