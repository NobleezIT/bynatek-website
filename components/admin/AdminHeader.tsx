
"use client";

import Link from "next/link";

import {
  Menu,
  ExternalLink,
} from "lucide-react";

import type { StaffRole } from "@/lib/auth/types";

import { ROLE_LABELS } from "@/lib/auth/permissions";

type AdminHeaderProps = {
  fullName: string;
  email: string;
  roles: StaffRole[];
  onMenuClick: () => void;
  mobileMenuOpen: boolean;
};

export default function AdminHeader({
  fullName,
  email,
  roles,
  onMenuClick,
  mobileMenuOpen,
}: AdminHeaderProps) {
  const initials = fullName
    .trim()
    .split(/\s+/)
    .filter(Boolean)
    .slice(0, 2)
    .map((name) => name.charAt(0))
    .join("")
    .toUpperCase() || "A";

  const roleNames = roles
    .map((role) => ROLE_LABELS[role])
    .join(", ");

  return (
    <header className="sticky top-0 z-20 flex h-20 items-center justify-between gap-4 border-b border-slate-200 bg-white px-4 sm:px-6">

      {/* Left section */}
      <div className="flex min-w-0 items-center gap-3">

        
        <button
          type="button"
          onClick={onMenuClick}
          aria-label="Open navigation"
          aria-expanded={mobileMenuOpen}
          aria-controls="admin-mobile-navigation"
          aria-haspopup="dialog"
          className="rounded-lg p-2 text-slate-600 transition hover:bg-slate-100 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-secondary lg:hidden"
        >
          <Menu className="h-6 w-6" aria-hidden="true" />
        </button>

        <div className="min-w-0">

          <h1 className="truncate text-base font-bold text-primary sm:text-lg">
            Administration
          </h1>

          <p className="hidden text-xs text-slate-500 sm:block">
            Bynatek Management Portal
          </p>

        </div>

      </div>

      {/* Right section */}
      <div className="flex min-w-0 items-center gap-3 sm:gap-5">

        <Link
          href="/"
          target="_blank"
          rel="noopener noreferrer"
          className="hidden items-center gap-2 rounded-lg border border-slate-200 px-3 py-2 text-xs font-medium text-slate-600 transition hover:bg-slate-100 md:flex"
        >
          <ExternalLink className="h-4 w-4" />
          View Website
        </Link>

        <div className="hidden h-9 w-px bg-slate-200 md:block" />

        <div className="flex min-w-0 items-center gap-3">

          <div className="hidden min-w-0 max-w-52 text-right sm:block">

            <p className="truncate text-sm font-semibold text-slate-700">
              {fullName}
            </p>

            <p
              title={roleNames}
              className="truncate text-xs text-slate-500"
            >
              {roleNames}
            </p>

          </div>

          <div
            title={`${fullName} — ${email}`}
            aria-label={`Signed in as ${fullName}`}
            className="flex h-11 w-11 shrink-0 items-center justify-center rounded-full bg-primary/10 text-sm font-bold text-primary"
          >
            {initials}
          </div>

        </div>

      </div>

    </header>
  );
}
