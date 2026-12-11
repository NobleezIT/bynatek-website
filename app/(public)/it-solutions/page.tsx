
import type { Metadata } from "next";
import Link from "next/link";
import { WhatsAppLink } from "@/components/services/WhatsAppLink";
import PageHeader from "@/components/ui/PageHeader";
import { itSolutionsCatalogue } from "@/lib/services/mvp-catalogue";

import {
  Laptop,
  Network,
  Globe,
  MessagesSquare,
  CheckCircle2,
  Monitor,
  MapPin,
  ClipboardList,
  Search,
  FileText,
  Wrench,
} from "lucide-react";

export const metadata: Metadata = {
  title: "IT Solutions",
  description:
    "Access computer support, networking, website development and IT consultancy services from Bynatek Digital Limited.",
};

const icons = {
  "computer-support": Laptop,
  "networking": Network,
  "web-solutions": Globe,
  "it-consultancy": MessagesSquare,
} as const;

const whatsappMessage = "Hi Bynatek, I'd like to discuss an IT project or support request.";

const process = [
  {
    number: "01",
    title: "Describe your IT needs",
    description:
      "Describe your technology challenge or project requirements.",
    icon: ClipboardList,
  },
  {
    number: "02",
    title: "Technical Assessment",
    description:
      "We assess your requirements and identify suitable solutions.",
    icon: Search,
  },
  {
    number: "03",
    title: "Receive a Quotation",
    description:
      "Review the proposed solution, estimated cost and delivery terms.",
    icon: FileText,
  },
  {
    number: "04",
    title: "Implementation",
    description:
      "Technical support or project implementation begins after approval.",
    icon: Wrench,
  },
];

export default function ITSolutionsPage() {
  return (
    <main>
      <PageHeader
        title="IT Solutions"
        image={{ src: "/images/it-collaboration.webp", alt: "IT professionals collaborating on a computer setup" }}
        description="Reliable technical support, digital solutions and technology consultancy for individuals, businesses and organisations."
      >
        <WhatsAppLink
          message={whatsappMessage}
          label="Discuss your IT needs"
          className="mt-7 inline-flex items-center gap-2 rounded-lg bg-white px-6 py-3 font-semibold text-primary hover:bg-slate-100"
        />
      </PageHeader>

      {/* IT service categories */}
      <section className="bg-white py-20">
        <div className="mx-auto max-w-7xl px-6 lg:px-8">

          <div className="mx-auto mb-12 max-w-3xl text-center">
            <span className="text-sm font-bold uppercase tracking-widest text-secondary">
              Technology That Works
            </span>

            <h2 className="mt-4 text-3xl font-bold text-primary sm:text-4xl">
              Practical IT Solutions for Everyday Challenges
            </h2>

            <p className="mt-4 leading-relaxed text-muted">
              From computer troubleshooting to business
              websites and technology infrastructure,
              we help you find the right solution.
            </p>
          </div>

          <div className="grid gap-8 md:grid-cols-2">

            {itSolutionsCatalogue.map((solution) => {
              const Icon = icons[solution.slug];

              return (
                <article
                  key={solution.slug}
                  className="flex flex-col rounded-2xl border border-border bg-white p-7 shadow-sm transition-shadow hover:shadow-lg sm:p-8"
                >
                  <div className="mb-6 w-fit rounded-xl bg-primary/10 p-4">
                    <Icon
                      size={36}
                      className="text-primary"
                    />
                  </div>

                  <h3 className="text-2xl font-bold text-primary">
                    {solution.title}
                  </h3>

                  <p className="mt-4 leading-relaxed text-muted">
                    {solution.description}
                  </p>

                  <ul className="my-7 flex-1 space-y-4">
                    {solution.features.map((feature) => (
                      <li
                        key={feature}
                        className="flex items-start gap-3 text-sm text-foreground"
                      >
                        <CheckCircle2
                          size={18}
                          className="mt-0.5 shrink-0 text-secondary"
                        />
                        {feature}
                      </li>
                    ))}
                  </ul>

                  <WhatsAppLink
                    message={`Hi Bynatek, I'd like to ask about ${solution.title}.`}
                    label="Discuss this solution"
                    className="inline-flex items-center justify-between gap-2 rounded-lg bg-primary px-6 py-4 text-sm font-semibold text-white transition-colors hover:bg-navy"
                  />
                </article>
              );
            })}

          </div>
        </div>
      </section>

      {/* Support methods */}
      <section className="bg-background py-20">
        <div className="mx-auto max-w-7xl px-6 lg:px-8">

          <div className="mb-12 text-center">
            <h2 className="text-3xl font-bold text-primary sm:text-4xl">
              Flexible Technical Support
            </h2>

            <p className="mt-4 text-muted">
              Choose a support method appropriate for
              your technology requirements.
            </p>
          </div>

          <div className="grid gap-6 md:grid-cols-2">

            <article className="rounded-2xl border border-border bg-white p-8">
              <Monitor
                size={38}
                className="mb-5 text-secondary"
              />

              <h3 className="text-xl font-bold text-primary">
                Remote IT Support
              </h3>

              <p className="mt-4 leading-relaxed text-muted">
                Receive technical assistance remotely for
                supported software, configuration and
                troubleshooting issues without requiring
                an onsite visit.
              </p>

              <p className="mt-4 text-sm text-muted">
                Remote access is only used with your
                explicit authorisation.
              </p>
            </article>

            <article className="rounded-2xl border border-border bg-white p-8">
              <MapPin
                size={38}
                className="mb-5 text-secondary"
              />

              <h3 className="text-xl font-bold text-primary">
                Onsite IT Support
              </h3>

              <p className="mt-4 leading-relaxed text-muted">
                Request onsite technical assistance for
                computer systems, networking installations
                and business technology requirements.
              </p>

              <p className="mt-4 text-sm text-muted">
                Onsite visits are subject to location,
                availability and prior arrangement.
              </p>
            </article>

          </div>
        </div>
      </section>

      {/* Service process */}
      <section className="bg-white py-20">
        <div className="mx-auto max-w-7xl px-6 lg:px-8">

          <div className="mb-12 text-center">
            <span className="text-sm font-bold uppercase tracking-widest text-secondary">
              Our Process
            </span>

            <h2 className="mt-4 text-3xl font-bold text-primary sm:text-4xl">
              How It Works
            </h2>

            <p className="mt-4 text-muted">
              A structured approach to resolving technology
              challenges and delivering digital solutions.
            </p>
          </div>

          <div className="grid gap-6 sm:grid-cols-2 lg:grid-cols-4">

            {process.map((step) => {
              const Icon = step.icon;

              return (
                <article
                  key={step.number}
                  className="rounded-xl border border-border p-6"
                >
                  <div className="mb-6 flex items-center justify-between">
                    <Icon
                      size={32}
                      className="text-secondary"
                    />

                    <span className="text-3xl font-bold text-slate-300">
                      {step.number}
                    </span>
                  </div>

                  <h3 className="text-lg font-bold text-primary">
                    {step.title}
                  </h3>

                  <p className="mt-3 text-sm leading-relaxed text-muted">
                    {step.description}
                  </p>
                </article>
              );
            })}

          </div>
        </div>
      </section>

      {/* Call to action */}
      <section className="bg-primary px-6 py-16 text-center text-white">

        <h2 className="text-3xl font-bold">
          Need Help With Technology?
        </h2>

        <p className="mx-auto mt-4 max-w-2xl leading-relaxed text-slate-200">
          Whether you need technical support, a business
          website or guidance on your IT infrastructure,
          tell us about your requirements.
        </p>

        <p className="mx-auto mt-3 max-w-2xl text-slate-200">
          If you pay by bank transfer, let us know in the chat and we’ll confirm once we’ve checked our bank account.
        </p>
        <div className="mt-8 flex flex-wrap justify-center gap-4">

          <WhatsAppLink
            message={whatsappMessage}
            label="Discuss your IT needs"
            className="inline-flex items-center gap-2 rounded-lg bg-white px-6 py-3 font-semibold text-primary hover:bg-slate-100"
          />

          <Link
            href="/contact"
            className="rounded-lg border border-white/40 px-6 py-3 font-semibold hover:bg-white/10"
          >
            Contact Us
          </Link>

        </div>
      </section>
    </main>
  );
}
