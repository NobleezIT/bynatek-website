
import Image from "next/image";
import Link from "next/link";
import {
  Mail,
  Phone,
  MapPin,
  MessageCircle,
  ArrowUpRight,
} from "lucide-react";

const quickLinks = [
  { name: "Home", href: "/" },
  { name: "About Us", href: "/about" },
  { name: "Resources", href: "/resources" },
  { name: "Contact Us", href: "/contact" },
];

const serviceLinks = [
  { name: "Bynatek Academy", href: "/academy" },
  { name: "Professional Services", href: "/services" },
  { name: "IT Solutions", href: "/it-solutions" },
  {
    name: "Find an Instructor",
    href: "/find-an-expert/instructor",
  },
  {
    name: "Find a Private Tutor",
    href: "/find-an-expert/private-tutor",
  },
  {
    name: "Become an Instructor",
    href: "/find-an-expert/become-an-instructor",
  },
];

const legalLinks = [
  { name: "Privacy Policy", href: "/privacy-policy" },
  { name: "Terms & Conditions", href: "/terms-and-conditions" },
  { name: "Safeguarding Policy", href: "/safeguarding-policy" },
];

export default function Footer() {
  const currentYear = 2026;

  return (
    <footer className="bg-navy text-white">
      <div className="mx-auto max-w-7xl px-6 py-14 lg:px-8">

        {/* Main footer content */}
        <div className="grid grid-cols-1 gap-10 sm:grid-cols-2 lg:grid-cols-4">

          {/* Company information */}
          <div>
            <Link href="/" aria-label="Bynatek homepage">
              <div className="inline-flex rounded-xl bg-white">
                <Image
                  src="/images/bynatek-logo.png"
                  alt="Bynatek Digital Limited"
                  width={120}
                  height={120}
                  className="object-contain"
                />
              </div>
            </Link>

            <h2 className="mt-4 text-lg font-bold">
              Bynatek Digital Limited
            </h2>

            <p className="mt-2 text-sm font-semibold text-accent">
              Technology. Learning. Solutions.
            </p>

            <p className="mt-4 text-sm leading-relaxed text-slate-300">
              Empowering individuals, businesses and organisations
              through technology education, professional services
              and practical digital solutions.
            </p>
          </div>

          {/* Quick links */}
          <div>
            <h2 className="mb-5 text-lg font-semibold">
              Quick Links
            </h2>

            <ul className="space-y-3">
              {quickLinks.map((link) => (
                <li key={link.href}>
                  <Link
                    href={link.href}
                    className="text-sm text-slate-300 transition-colors hover:text-white"
                  >
                    {link.name}
                  </Link>
                </li>
              ))}
            </ul>
          </div>

          {/* Service links */}
          <div>
            <h2 className="mb-5 text-lg font-semibold">
              Our Services
            </h2>

            <ul className="space-y-3">
              {serviceLinks.map((link) => (
                <li key={link.href}>
                  <Link
                    href={link.href}
                    className="text-sm text-slate-300 transition-colors hover:text-white"
                  >
                    {link.name}
                  </Link>
                </li>
              ))}
            </ul>
          </div>

          {/* Contact information */}
          <div>
            <h2 className="mb-5 text-lg font-semibold">
              Contact Us
            </h2>

            <div className="space-y-4 text-sm text-slate-300">

              <div className="flex items-center gap-3">
                <MapPin size={18} className="shrink-0 text-accent" />
                <span>Nigeria</span>
              </div>

              <a
                href="tel:+2348153486270"
                className="flex items-center gap-3 hover:text-white"
              >
                <Phone size={18} className="shrink-0 text-accent" />
                <span>08153486270</span>
              </a>

              <a
                href="mailto:bynatekdig@gmail.com"
                className="flex items-center gap-3 hover:text-white"
              >
                <Mail size={18} className="shrink-0 text-accent" />
                <span className="break-all">
                  bynatekdig@gmail.com
                </span>
              </a>

              <a
                href="https://wa.me/2348153486270"
                target="_blank"
                rel="noopener noreferrer"
                className="flex items-center gap-3 hover:text-white"
              >
                <MessageCircle
                  size={18}
                  className="shrink-0 text-accent"
                />
                <span>Chat on WhatsApp</span>
                <ArrowUpRight size={14} />
              </a>

            </div>
          </div>

        </div>

        {/* Bottom footer */}
        <div className="mt-12 border-t border-white/20 pt-6">
          <div className="flex flex-col gap-4 lg:flex-row lg:items-center lg:justify-between">

            <p className="text-sm text-slate-300">
              &copy; {currentYear} Bynatek Digital Limited.
              All rights reserved.
            </p>

            <nav
              aria-label="Legal navigation"
              className="flex flex-wrap gap-x-5 gap-y-3"
            >
              {legalLinks.map((link) => (
                <Link
                  key={link.href}
                  href={link.href}
                  className="text-xs text-slate-300 hover:text-white"
                >
                  {link.name}
                </Link>
              ))}
            </nav>

          </div>
        </div>

      </div>
    </footer>
  );
}
