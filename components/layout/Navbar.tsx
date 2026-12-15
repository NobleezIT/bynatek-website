
"use client";

import Image from "next/image";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { useState } from "react";
import { Menu, X } from "lucide-react";

const navigation = [
  { name: "Home", href: "/" },
  { name: "Academy", href: "/academy" },
  { name: "About Us", href: "/about" },
  { name: "Professional Services", href: "/services" },
  { name: "IT Solutions", href: "/it-solutions" },
  { name: "Find an Expert", href: "/find-an-expert" },
  { name: "Resources", href: "/resources" },
];

export default function Navbar() {
  const [menuOpen, setMenuOpen] = useState(false);
  const pathname = usePathname();

  function isActive(href: string) {
    return href === "/"
      ? pathname === "/"
      : pathname === href || pathname.startsWith(href + "/");
  }

  return (
    <header className="sticky top-0 z-50 border-b border-border bg-white shadow-sm">

      {/* Main navigation */}
      <div className="content-shell flex items-center justify-between gap-4">

        {/* Official logo */}
        <Link href="/" aria-label="Bynatek homepage">
          <Image
            src="/images/bynatek-logo.png"
            alt="Bynatek Digital Limited"
            width={100}
            height={100}
            priority
            className="h-[4.5rem] w-[4.5rem] object-contain sm:h-20 sm:w-20"
          />
        </Link>

        {/* Desktop navigation */}
        <nav
          aria-label="Main navigation"
          className="hidden items-center gap-5 xl:flex"
        >
          {navigation.map((item) => (
            <Link
              key={item.href}
              href={item.href}
              aria-current={
                isActive(item.href) ? "page" : undefined
              }
              className={`public-nav-link text-sm font-medium motion-safe:transition-colors hover:text-secondary ${
                isActive(item.href)
                  ? "text-primary"
                  : "text-foreground"
              }`}
            >
              {item.name}
            </Link>
          ))}

          <Link
            href="/contact"
            className="brand-action brand-action-primary"
          >
            Contact Us
          </Link>
        </nav>

        {/* Mobile menu button */}
        <button
          type="button"
          onClick={() => setMenuOpen(!menuOpen)}
          aria-label={menuOpen ? "Close menu" : "Open menu"}
          aria-expanded={menuOpen}
          aria-controls="mobile-navigation"
          className="press-feedback rounded-md p-2 text-primary xl:hidden"
        >
          {menuOpen ? <X size={28} /> : <Menu size={28} />}
        </button>

      </div>

      {/* Mobile navigation */}
      {menuOpen && (
        <nav
          id="mobile-navigation"
          aria-label="Mobile navigation"
          className="mobile-menu-enter border-t border-border bg-white px-6 py-4 xl:hidden"
        >
          <div className="flex flex-col gap-2">

            {navigation.map((item) => (
              <Link
                key={item.href}
                href={item.href}
                onClick={() => setMenuOpen(false)}
                aria-current={
                  isActive(item.href) ? "page" : undefined
                }
                className={`rounded-md px-4 py-3 text-sm font-medium ${
                  isActive(item.href)
                    ? "bg-primary/10 text-primary"
                    : "text-foreground hover:bg-background"
                }`}
              >
                {item.name}
              </Link>
            ))}

            <Link
              href="/contact"
              onClick={() => setMenuOpen(false)}
              className="mt-2 rounded-lg bg-primary px-5 py-3 text-center font-semibold text-white"
            >
              Contact Us
            </Link>

          </div>
        </nav>
      )}

    </header>
  );
}
