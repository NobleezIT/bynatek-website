
"use client";

import { useEffect, useState } from "react";

import type { AuthenticatedStaff } from "@/lib/auth/types";

import AdminSidebar from "./AdminSidebar";
import AdminHeader from "./AdminHeader";

type AdminShellProps = {
  staff: AuthenticatedStaff;
  children: React.ReactNode;
};

export default function AdminShell({
  staff,
  children,
}: AdminShellProps) {
  const [mobileMenuOpen, setMobileMenuOpen] =
    useState(false);

  useEffect(() => {
    if (!mobileMenuOpen) return;

    function handleKeyDown(event: KeyboardEvent) {
      if (event.key === "Escape") {
        setMobileMenuOpen(false);
      }
    }

    window.addEventListener(
      "keydown",
      handleKeyDown
    );

    return () => {
      window.removeEventListener(
        "keydown",
        handleKeyDown
      );
    };
  }, [mobileMenuOpen]);

  return (
    <div className="min-h-screen bg-slate-100">

      {/* Desktop sidebar */}
      <div className="fixed inset-y-0 left-0 z-30 hidden w-72 lg:block">

        <AdminSidebar roles={staff.roles} />

      </div>

      {/* Mobile navigation */}
      {mobileMenuOpen && (
        <div className="fixed inset-0 z-50 lg:hidden">

          <button
            type="button"
            aria-label="Close navigation overlay"
            onClick={() => setMobileMenuOpen(false)}
            className="absolute inset-0 bg-slate-950/50"
          />

          <div className="absolute inset-y-0 left-0 w-72 max-w-[85vw] shadow-2xl">

            <AdminSidebar
              roles={staff.roles}
              onClose={() =>
                setMobileMenuOpen(false)
              }
            />

          </div>

        </div>
      )}

      {/* Main workspace */}
      <div className="min-w-0 lg:pl-72">

        <AdminHeader
          fullName={staff.fullName}
          email={staff.email}
          roles={staff.roles}
          onMenuClick={() =>
            setMobileMenuOpen(true)
          }
        />

        <div className="p-4 sm:p-6 lg:p-8">
          {children}
        </div>

      </div>

    </div>
  );
}
