
"use client";

import Image from "next/image";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { useState } from "react";
import { Menu, X, Mail, Phone } from "lucide-react";

const navigation = [
  { name: "Home", href: "/" },
  { name: "About Us", href: "/about" },
  { name: "Academy", href: "/academy" },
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
    <header className="sticky top-0 z-50 bg-white shadow-sm">

      {/* Top contact bar */}
      <div className="bg-primary text-white">
        <div className="mx-auto flex max-w-7xl flex-wrap items-center justify-center gap-x-6 gap-y-2 px-4 py-2 text-xs sm:justify-between">

          <a
            href="mailto:bynatekdig@gmail.com"
            className="flex items-center gap-2 hover:underline"
          >
            <Mail size={14} />
            bynatekdig@gmail.com
          </a>

          <a
            href="tel:+2348153486270"
            className="flex items-center gap-2 hover:underline"
          >
            <Phone size={14} />
            08153486270
          </a>

        </div>
      </div>

      {/* Main navigation */}
      <div className="mx-auto flex max-w-7xl items-center justify-between px-4 sm:px-6">

        {/* Official logo */}
        <Link href="/" aria-label="Bynatek homepage">
          <Image
            src="/images/bynatek-logo.png"
            alt="Bynatek Digital Limited"
            width={100}
            height={100}
            priority
            className="h-24 w-24 object-contain"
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
              className={`text-sm font-medium transition-colors hover:text-secondary ${
                isActive(item.href)
                  ? "text-primary underline underline-offset-8"
                  : "text-foreground"
              }`}
            >
              {item.name}
            </Link>
          ))}

          <Link
            href="/contact"
            className="rounded-lg bg-primary px-5 py-3 text-sm font-semibold text-white transition-colors hover:bg-navy"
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
          className="rounded-md p-2 text-primary xl:hidden"
        >
          {menuOpen ? <X size={28} /> : <Menu size={28} />}
        </button>

      </div>

      {/* Mobile navigation */}
      {menuOpen && (
        <nav
          id="mobile-navigation"
          aria-label="Mobile navigation"
          className="border-t border-border bg-white px-6 py-4 xl:hidden"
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
