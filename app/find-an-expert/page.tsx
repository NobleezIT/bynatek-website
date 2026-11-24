
import type { Metadata } from "next";
import Link from "next/link";
import PageHeader from "@/components/ui/PageHeader";

import {
  Presentation,
  BookOpen,
  UsersRound,
  ArrowRight,
  CheckCircle2,
  ClipboardList,
  Search,
  Handshake,
  ShieldCheck,
} from "lucide-react";

export const metadata: Metadata = {
  title: "Find an Expert",
  description:
    "Connect with instructors and private tutors through Bynatek's managed professional matching service.",
};

const options = [
  {
    title: "Find an Instructor",
    description:
      "Request a skilled instructor for professional training, workshops, bootcamps and organisational learning programmes.",
    icon: Presentation,
    features: [
      "Corporate training",
      "Technology bootcamps",
      "Professional workshops",
      "Educational institutions",
    ],
    href: "/find-an-expert/instructor",
    button: "Request an Instructor",
  },
  {
    title: "Find a Private Tutor",
    description:
      "Request personalised learning support based on your educational needs, skill level and learning objectives.",
    icon: BookOpen,
    features: [
      "Academic learning support",
      "Technology and digital skills",
      "Individual and group learning",
      "Online or supervised onsite lessons",
    ],
    href: "/find-an-expert/private-tutor",
    button: "Request a Private Tutor",
  },
  {
    title: "Become an Instructor",
    description:
      "Apply to join Bynatek's professional network and contribute your expertise to learning and training opportunities.",
    icon: UsersRound,
    features: [
      "Professional training opportunities",
      "Flexible engagements",
      "Skills-based matching",
      "Managed service coordination",
    ],
    href: "/find-an-expert/become-an-instructor",
    button: "Apply to Join",
  },
];

const process = [
  {
    title: "Submit Your Requirements",
    description:
      "Tell us about your learning or training needs.",
    icon: ClipboardList,
  },
  {
    title: "Professional Matching",
    description:
      "Bynatek reviews your request and identifies suitable candidates.",
    icon: Search,
  },
  {
    title: "Confirm the Arrangement",
    description:
      "Review the proposed professional, scope and quotation.",
    icon: Handshake,
  },
  {
    title: "Coordinated Delivery",
    description:
      "Bynatek coordinates the agreed engagement and service delivery.",
    icon: ShieldCheck,
  },
];

export default function FindAnExpertPage() {
  return (
    <main>
      <PageHeader
        title="Find an Expert"
        description="Connect with suitable instructors and private tutors through Bynatek's managed professional matching service."
      />

      {/* Expert matching options */}
      <section className="bg-white py-20">
        <div className="mx-auto max-w-7xl px-6 lg:px-8">
          <div className="mx-auto mb-12 max-w-3xl text-center">
            <span className="text-sm font-bold uppercase tracking-widest text-secondary">
              Connecting People and Expertise
            </span>

            <h2 className="mt-4 text-3xl font-bold text-primary sm:text-4xl">
              Find the Right Professional
            </h2>

            <p className="mt-4 leading-relaxed text-muted">
              Whether you need an instructor, personalised
              learning support or opportunities to share
              your expertise, Bynatek helps coordinate
              the right connections.
            </p>
          </div>

          <div className="grid gap-6 lg:grid-cols-3">
            {options.map((option) => {
              const Icon = option.icon;

              return (
                <article
                  key={option.title}
                  className="flex flex-col rounded-2xl border border-border bg-white p-7 shadow-sm transition-shadow hover:shadow-lg"
                >
                  <div className="mb-6 w-fit rounded-xl bg-primary/10 p-4">
                    <Icon size={36} className="text-primary" />
                  </div>

                  <h3 className="text-2xl font-bold text-primary">
                    {option.title}
                  </h3>

                  <p className="mt-4 text-sm leading-relaxed text-muted">
                    {option.description}
                  </p>

                  <ul className="my-7 flex-1 space-y-4">
                    {option.features.map((feature) => (
                      <li
                        key={feature}
                        className="flex items-start gap-3 text-sm"
                      >
                        <CheckCircle2
                          size={18}
                          className="mt-0.5 shrink-0 text-secondary"
                        />
                        {feature}
                      </li>
                    ))}
                  </ul>

                  <Link
                    href={option.href}
                    className="inline-flex items-center justify-between gap-2 rounded-lg bg-primary px-5 py-4 text-sm font-semibold text-white hover:bg-navy"
                  >
                    {option.button}
                    <ArrowRight size={18} />
                  </Link>
                </article>
              );
            })}
          </div>
        </div>
      </section>

      {/* Matching process */}
      <section className="bg-background py-20">
        <div className="mx-auto max-w-7xl px-6 lg:px-8">
          <div className="mb-12 text-center">
            <h2 className="text-3xl font-bold text-primary sm:text-4xl">
              How Expert Matching Works
            </h2>

            <p className="mt-4 text-muted">
              A managed process designed around your requirements.
            </p>
          </div>

          <div className="grid gap-6 sm:grid-cols-2 lg:grid-cols-4">
            {process.map((step, index) => {
              const Icon = step.icon;

              return (
                <article
                  key={step.title}
                  className="rounded-xl border border-border bg-white p-6"
                >
                  <div className="mb-6 flex items-center justify-between">
                    <Icon size={32} className="text-secondary" />

                    <span className="text-3xl font-bold text-slate-300">
                      {String(index + 1).padStart(2, "0")}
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

      {/* Professional standards */}
      <section className="bg-white py-16">
        <div className="mx-auto max-w-5xl px-6">
          <div className="rounded-2xl border border-border bg-background p-8">
            <ShieldCheck
              size={40}
              className="mb-5 text-secondary"
            />

            <h2 className="text-2xl font-bold text-primary">
              Professional Standards and Safeguarding
            </h2>

            <p className="mt-4 leading-relaxed text-muted">
              Professionals are required to undergo appropriate
              screening before being approved for engagements.
              Learning arrangements involving minors must be
              coordinated by a parent or legal guardian and
              follow appropriate safeguarding requirements.
            </p>

            <Link
              href="/safeguarding-policy"
              className="mt-6 inline-flex items-center gap-2 font-semibold text-primary hover:text-secondary"
            >
              Safeguarding Policy
              <ArrowRight size={18} />
            </Link>
          </div>
        </div>
      </section>

      {/* Contact CTA */}
      <section className="bg-primary px-6 py-16 text-center text-white">
        <h2 className="text-3xl font-bold">
          Not Sure Which Option You Need?
        </h2>

        <p className="mx-auto mt-4 max-w-2xl text-slate-200">
          Contact Bynatek to discuss your requirements
          and explore suitable learning arrangements.
        </p>

        <Link
          href="/contact"
          className="mt-8 inline-flex items-center gap-2 rounded-lg bg-white px-6 py-3 font-semibold text-primary hover:bg-slate-100"
        >
          Contact Us
          <ArrowRight size={18} />
        </Link>
      </section>
    </main>
  );
}
