
import type { Metadata } from "next";
import Link from "next/link";
import PageHeader from "@/components/ui/PageHeader";
import { company, contactLinks } from "@/lib/company";

import {
  Mail,
  Phone,
  MessageCircle,
  MapPin,
  ArrowRight,
  GraduationCap,
  BriefcaseBusiness,
  Laptop,
  UsersRound,
  ClipboardList,
} from "lucide-react";

export const metadata: Metadata = {
  title: "Contact Us",
  description:
    "Contact Bynatek Digital Limited for technology training, professional services, IT solutions and expert matching enquiries.",
};

const contactMethods = [
  {
    title: "Email Us",
    value: company.email,
    description:
      "Send us your enquiries and general questions.",
    href: contactLinks.email,
    icon: Mail,
    external: false,
  },
  {
    title: "Call Us",
    value: company.phoneDisplay,
    description:
      "Speak with us about your requirements.",
    href: contactLinks.phone,
    icon: Phone,
    external: false,
  },
  {
    title: "WhatsApp",
    value: company.phoneDisplay,
    description:
      "Connect with us through WhatsApp.",
    href: contactLinks.whatsapp,
    icon: MessageCircle,
    external: true,
  },
];

const serviceLinks = [
  {
    title: "Training & Course Enquiries",
    description:
      "Explore available courses and learning opportunities.",
    href: "/academy",
    icon: GraduationCap,
  },
  {
    title: "Professional Services",
    description:
      "Request data, research or business support.",
    href: "/services",
    icon: BriefcaseBusiness,
  },
  {
    title: "IT Solutions",
    description:
      "Explore technical support and digital solutions.",
    href: "/it-solutions",
    icon: Laptop,
  },
  {
    title: "Find an Expert",
    description:
      "Request an instructor or private tutor.",
    href: "/find-an-expert",
    icon: UsersRound,
  },
];

export default function ContactPage() {
  return (
    <main>
      <PageHeader
        title="Contact Us"
        description="Get in touch with Bynatek Digital Limited. We are here to discuss your learning, business and technology requirements."
      />

      {/* Contact information */}
      <section className="bg-white py-20">
        <div className="mx-auto max-w-7xl px-6 lg:px-8">

          <div className="mb-12 text-center">
            <span className="text-sm font-bold uppercase tracking-widest text-secondary">
              Get in Touch
            </span>

            <h2 className="mt-4 text-3xl font-bold text-primary sm:text-4xl">
              We Would Love to Hear From You
            </h2>

            <p className="mx-auto mt-4 max-w-2xl leading-relaxed text-muted">
              Choose your preferred communication channel
              and tell us how we can assist you.
            </p>
          </div>

          <div className="grid gap-6 md:grid-cols-3">

            {contactMethods.map((method) => {
              const Icon = method.icon;

              return (
                <article
                  key={method.title}
                  className="flex flex-col items-center rounded-2xl border border-border bg-white p-8 text-center shadow-sm"
                >
                  <div className="mb-6 rounded-xl bg-primary/10 p-4">
                    <Icon
                      size={32}
                      className="text-primary"
                    />
                  </div>

                  <h3 className="text-xl font-bold text-primary">
                    {method.title}
                  </h3>

                  <a
                    href={method.href}
                    target={
                      method.external ? "_blank" : undefined
                    }
                    rel={
                      method.external
                        ? "noopener noreferrer"
                        : undefined
                    }
                    className="mt-4 break-all font-semibold text-secondary hover:text-primary"
                  >
                    {method.value}
                  </a>

                  <p className="mt-4 text-sm leading-relaxed text-muted">
                    {method.description}
                  </p>
                </article>
              );
            })}

          </div>
        </div>
      </section>

      {/* General enquiries and location */}
      <section className="bg-background py-20">
        <div className="mx-auto grid max-w-7xl items-start gap-12 px-6 lg:grid-cols-2 lg:px-8">

          <div>
            <span className="text-sm font-bold uppercase tracking-widest text-secondary">
              General Enquiries
            </span>

            <h2 className="mt-4 text-3xl font-bold text-primary sm:text-4xl">
              How Can We Help You?
            </h2>

            <p className="mt-5 leading-relaxed text-muted">
              Have a question about Bynatek, our services,
              potential partnerships or business opportunities?
              Contact us to discuss your requirements.
            </p>

            <div className="mt-8 rounded-xl border border-border bg-white p-6">

              <div className="flex items-start gap-4">
                <MapPin
                  size={28}
                  className="shrink-0 text-secondary"
                />

                <div>
                  <h3 className="text-lg font-bold text-primary">
                    Service Location
                  </h3>

                  <p className="mt-2 font-semibold">
                    {company.country}
                  </p>

                  <p className="mt-3 text-sm leading-relaxed text-muted">
                    Remote services are available to customers
                    across Nigeria. Onsite services are subject
                    to location, availability and prior
                    arrangement.
                  </p>
                </div>
              </div>

            </div>

            <p className="mt-6 text-sm leading-relaxed text-muted">
              For your privacy and security, please do not
              send passwords, banking credentials or other
              sensitive information through general enquiries.
            </p>
          </div>

          {/* Future enquiry form */}
          <div className="rounded-2xl border border-border bg-white p-8 shadow-sm">

            <ClipboardList
              size={36}
              className="mb-5 text-secondary"
            />

            <h2 className="text-2xl font-bold text-primary">
              Send Us a Message
            </h2>

            <p className="mt-4 leading-relaxed text-muted">
              Our online enquiry form is currently being
              prepared. In the meantime, you can contact
              us directly through email or WhatsApp.
            </p>

            <div className="mt-8 space-y-4">

              <a
                href={contactLinks.email}
                className="flex items-center justify-center gap-3 rounded-lg bg-primary px-6 py-4 font-semibold text-white hover:bg-navy"
              >
                <Mail size={20} />
                Send an Email
              </a>

              <a
                href={contactLinks.whatsapp}
                target="_blank"
                rel="noopener noreferrer"
                className="flex items-center justify-center gap-3 rounded-lg border border-green-600 px-6 py-4 font-semibold text-green-700 hover:bg-green-50"
              >
                <MessageCircle size={20} />
                Chat on WhatsApp
              </a>

            </div>
          </div>

        </div>
      </section>

      {/* Service-specific enquiries */}
      <section className="bg-white py-20">
        <div className="mx-auto max-w-7xl px-6 lg:px-8">

          <div className="mb-12 text-center">
            <h2 className="text-3xl font-bold text-primary sm:text-4xl">
              Looking for a Specific Service?
            </h2>

            <p className="mx-auto mt-4 max-w-2xl text-muted">
              Visit the relevant service section to learn
              more about our offerings and request assistance.
            </p>
          </div>

          <div className="grid gap-6 sm:grid-cols-2 lg:grid-cols-4">

            {serviceLinks.map((service) => {
              const Icon = service.icon;

              return (
                <Link
                  key={service.title}
                  href={service.href}
                  className="group flex flex-col rounded-xl border border-border p-6 transition-shadow hover:shadow-md"
                >
                  <Icon
                    size={32}
                    className="mb-5 text-secondary"
                  />

                  <h3 className="text-lg font-bold text-primary">
                    {service.title}
                  </h3>

                  <p className="mt-3 flex-1 text-sm leading-relaxed text-muted">
                    {service.description}
                  </p>

                  <span className="mt-6 inline-flex items-center gap-2 text-sm font-semibold text-secondary group-hover:text-primary">
                    Explore
                    <ArrowRight size={16} />
                  </span>
                </Link>
              );
            })}

          </div>
        </div>
      </section>
    </main>
  );
}
