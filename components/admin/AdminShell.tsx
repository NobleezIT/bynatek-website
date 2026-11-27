
"use client";

import { useEffect, useRef, useState } from "react";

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

  const dialogRef = useRef<HTMLDialogElement>(null);

  function openMobileMenu() {
    const dialog = dialogRef.current;

    if (dialog && !dialog.open) {
      dialog.showModal();
      setMobileMenuOpen(true);
    }
  }

  function closeMobileMenu() {
    const dialog = dialogRef.current;

    if (dialog?.open) {
      dialog.close();
    }

    setMobileMenuOpen(false);
  }

  useEffect(() => {
    if (!mobileMenuOpen) return;

    const previousOverflow =
      document.body.style.overflow;

    document.body.style.overflow = "hidden";

    return () => {
      document.body.style.overflow =
        previousOverflow;
    };
  }, [mobileMenuOpen]);

  useEffect(() => {
    const desktopMedia = window.matchMedia(
      "(min-width: 1024px)"
    );

    function handleResize(event: MediaQueryListEvent) {
      if (event.matches) {
        dialogRef.current?.close();
        setMobileMenuOpen(false);
      }
    }

    desktopMedia.addEventListener(
      "change",
      handleResize
    );

    return () => {
      desktopMedia.removeEventListener(
        "change",
        handleResize
      );
    };
  }, []);

  return (
    <div className="min-h-screen bg-slate-100">

      {/* Desktop sidebar */}
      <div className="fixed inset-y-0 left-0 z-30 hidden w-72 lg:block">

        <AdminSidebar roles={staff.roles} />

      </div>

      {/* Mobile navigation */}
      <dialog
        ref={dialogRef}
        id="admin-mobile-navigation"
        aria-label="Administrator navigation menu"
        aria-modal="true"
        onClose={() => setMobileMenuOpen(false)}
        onClick={(event) => {
          if (event.target === event.currentTarget) {
            closeMobileMenu();
          }
        }}
        className="fixed inset-0 m-0 h-dvh max-h-none w-full max-w-none border-0 bg-transparent p-0 backdrop:bg-slate-950/50"
      >

        <div className="h-full w-72 max-w-[85vw] shadow-2xl">

          <AdminSidebar
            roles={staff.roles}
            onClose={closeMobileMenu}
          />

        </div>

      </dialog>

      {/* Main workspace */}
      <div className="min-w-0 lg:pl-72">

        <AdminHeader
          fullName={staff.fullName}
          email={staff.email}
          roles={staff.roles}
          onMenuClick={openMobileMenu}
          mobileMenuOpen={mobileMenuOpen}
        />

        <div className="p-4 sm:p-6 lg:p-8">
          {children}
        </div>

      </div>

    </div>
  );
}
