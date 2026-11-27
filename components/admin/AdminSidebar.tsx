
"use client";

import Image from "next/image";
import Link from "next/link";
import { usePathname } from "next/navigation";

import {
  LayoutDashboard,
  Users,
  GraduationCap,
  BriefcaseBusiness,
  Monitor,
  ContactRound,
  Wallet,
  Newspaper,
  ShieldCheck,
  ClipboardList,
  Settings,
  X,
  type LucideIcon,
} from "lucide-react";

import type { StaffRole } from "@/lib/auth/types";

import {
  getAdminNavigation,
  type AdminNavigationIcon,
} from "@/lib/admin/navigation";

import LogoutButton from "./LogoutButton";

const ICONS: Record<AdminNavigationIcon, LucideIcon> = {
  dashboard: LayoutDashboard,
  customers: Users,
  academy: GraduationCap,
  services: BriefcaseBusiness,
  "it-solutions": Monitor,
  experts: ContactRound,
  finance: Wallet,
  resources: Newspaper,
  staff: ShieldCheck,
  audit: ClipboardList,
  settings: Settings,
};

type AdminSidebarProps = {
  roles: StaffRole[];
  onClose?: () => void;
};

export default function AdminSidebar({
  roles,
  onClose,
}: AdminSidebarProps) {
  const pathname = usePathname();

  const navigation = getAdminNavigation(roles);

  function isActive(href: string) {
    if (href === "/admin") {
      return pathname === href;
    }

    return (
      pathname === href ||
      pathname.startsWith(`${href}/`)
    );
  }

  return (
    <aside className="flex h-full w-full flex-col bg-primary text-white">

      {/* Brand section */}
      <div className="flex items-center gap-3 border-b border-white/10 px-5 py-5">

        <div className="flex h-12 w-12 shrink-0 items-center justify-center rounded-lg bg-white">

          <Image
            src="/images/bynatek-logo.png"
            alt="Bynatek Digital Limited"
            width={48}
            height={48}
            className="object-contain"
          />

        </div>

        <div className="min-w-0 flex-1">
          <h2 className="text-lg font-bold tracking-wide">
            BYNATEK
          </h2>

          <p className="text-xs text-sky-200">
            Administration Portal
          </p>
        </div>

        {onClose && (
          <button
            type="button"
            onClick={onClose}
            aria-label="Close navigation"
            autoFocus
            className="rounded-lg p-2 text-slate-200 hover:bg-white/10 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-white lg:hidden"
          >
            <X className="h-5 w-5" auto-hidden="true" />
          </button>
        )}

      </div>

      {/* Navigation */}
      <nav
        aria-label="Administrator navigation"
        className="admin-scrollbar min-h-0 flex-1 space-y-6 overflow-y-auto px-3 py-6"
      >

        {navigation.map((group) => (
          <div key={group.label}>

            <h3 className="mb-3 px-3 text-[11px] font-semibold uppercase tracking-wider text-sky-200/70">
              {group.label}
            </h3>

            <div className="space-y-1">

              {group.items.map((item) => {
                const Icon = ICONS[item.icon];
                const active = isActive(item.href);

                if (!item.enabled) {
                  return (
                    <div
                      key={item.href}
                      aria-disabled="true"
                      className="flex cursor-not-allowed items-center gap-3 rounded-lg px-3 py-3 text-sm text-slate-300/70"
                    >
                      <Icon className="h-5 w-5 shrink-0" />

                      <span className="flex-1">
                        {item.label}
                      </span>

                      <span className="rounded bg-white/10 px-2 py-0.5 text-[10px]">
                        Soon
                      </span>
                    </div>
                  );
                }

                return (
                  <Link
                    key={item.href}
                    href={item.href}
                    onClick={onClose}
                    aria-current={
                      active ? "page" : undefined
                    }
                    className={`flex items-center gap-3 rounded-lg px-3 py-3 text-sm font-medium transition ${
                      active
                        ? "bg-secondary text-white shadow-sm"
                        : "text-slate-200 hover:bg-white/10 hover:text-white"
                    }`}
                  >
                    <Icon className="h-5 w-5 shrink-0" />

                    <span>{item.label}</span>
                  </Link>
                );
              })}

            </div>

          </div>
        ))}

      </nav>

      {/* Footer */}
      <div className="border-t border-white/10 p-3">

        <LogoutButton />

        <p className="mt-3 px-4 text-[11px] text-slate-300/60">
          Bynatek Digital Limited
        </p>

      </div>

    </aside>
  );
}
