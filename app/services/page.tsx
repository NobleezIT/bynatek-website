
import type { Metadata } from "next";
import Link from "next/link";
import PageHeader from "@/components/ui/PageHeader";

import {
  ChartNoAxesCombined,
  FileChartColumn,
  Building2,
  BriefcaseBusiness,
  CheckCircle2,
  ArrowRight,
  ClipboardList,
  MessagesSquare,
  FileText,
  Handshake,
  Monitor,
  MapPin,
} from "lucide-react";

export const metadata: Metadata = {
  title: "Professional Services",
  description:
    "Access professional data analytics, research data support, CAC registration assistance and business consultancy services through Bynatek Digital Limited.",
};

const services = [
  {
    title: "Data Analytics & Business Intelligence",
    slug: "data-analytics",
    icon: ChartNoAxesCombined,
    description:
      "Transform raw data into meaningful insights that support informed decisions and business growth.",
    features: [
      "Data cleaning and processing",
      "Exploratory data analysis",
      "Data visualisation and dashboards",
      "Business intelligence and reporting",
      "Excel, Power BI, SQL and Python solutions",
    ],
  },
  {
    title: "Research Data Support",
    slug: "research-support",
    icon: FileChartColumn,
    description:
      "Access technical and analytical guidance to support credible, independent research.",
    features: [
      "Research methodology guidance",
      "Statistical data analysis",
      "Data preparation and validation",
      "Interpretation of analytical results",
      "Research charts and visualisations",
    ],
  },
  {
    title: "CAC & Business Registration",
    slug: "business-registration",
    icon: Building2,
    description:
      "Receive guidance and administrative assistance with formalising your business in Nigeria.",
    features: [
      "Business name registration assistance",
      "Limited company registration assistance",
      "Business registration guidance",
      "Documentation support",
      "Business formalisation consultancy",
    ],
  },
  {
    title: "Business & Digital Consultancy",
    slug: "business-consultancy",
    icon: BriefcaseBusiness,
    description:
      "Improve business operations through practical technology and digital strategies.",
    features: [
      "Business process improvement",
      "Digital transformation guidance",
      "Technology adoption",
      "Digital workflow optimisation",
      "Business and technology consultancy",
    ],
  },
];

const process = [
  {
    number: "01",
    title: "Submit a Request",
    description:
      "Tell us about your requirements and the service you need.",
    icon: ClipboardList,
  },
  {
    number: "02",
    title: "Requirements Review",
    description:
      "We review your request and discuss the project scope.",
    icon: MessagesSquare,
  },
  {
    number: "03",
    title: "Receive a Quotation",
    description:
      "Receive a quotation based on the agreed requirements.",
    icon: FileText,
  },
  {
    number: "04",
    title: "Service Delivery",
    description:
      "Work begins after the scope and payment terms are agreed.",
    icon: Handshake,
  },
];

export default function ServicesPage() {
  return (
    <main>
      <PageHeader
        title="Professional Services"
        description="Practical data, research and business solutions designed to help individuals, businesses and organisations achieve their objectives."
      />

      {/* Service categories */}
      <section className="bg-white py-20">
        <div className="mx-auto max-w-7xl px-6 lg:px-8">

          <div className="mx-auto mb-12 max-w-3xl text-center">
            <span className="text-sm font-bold uppercase tracking-widest text-secondary">
              Our Expertise
            </span>

            <h2 className="mt-4 text-3xl font-bold text-primary sm:text-4xl">
              Professional Solutions for Your Needs
            </h2>

            <p className="mt-4 leading-relaxed text-muted">
              Explore our professional services and request
              a solution tailored to your specific requirements.
            </p>
          </div>

          <div className="grid gap-8 md:grid-cols-2">

            {services.map((service) => {
              const Icon = service.icon;

              return (
                <article
                  key={service.slug}
                  className="flex flex-col rounded-2xl border border-border bg-white p-7 shadow-sm transition-shadow hover:shadow-lg sm:p-8"
                >
                  <div className="mb-6 w-fit rounded-xl bg-primary/10 p-4">
                    <Icon size={36} className="text-primary" />
                  </div>

                  <h3 className="text-2xl font-bold text-primary">
                    {service.title}
                  </h3>

                  <p className="mt-4 leading-relaxed text-muted">
                    {service.description}
                  </p>

                  <ul className="my-7 flex-1 space-y-4">
                    {service.features.map((feature) => (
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

                  <Link
                    href={`/services/request?service=${service.slug}`}
                    className="inline-flex items-center justify-between rounded-lg bg-primary px-6 py-4 text-sm font-semibold text-white transition-colors hover:bg-navy"
                  >
                    Request This Service
                    <ArrowRight size={18} />
                  </Link>
                </article>
              );
            })}

          </div>
        </div>
      </section>

      {/* Service delivery methods */}
      <section className="bg-background py-20">
        <div className="mx-auto max-w-7xl px-6 lg:px-8">

          <div className="mb-12 text-center">
            <h2 className="text-3xl font-bold text-primary sm:text-4xl">
              Flexible Service Delivery
            </h2>

            <p className="mt-4 text-muted">
              Access professional support through the delivery
              method that suits your requirements.
            </p>
          </div>

          <div className="grid gap-6 md:grid-cols-2">

            <article className="rounded-2xl border border-border bg-white p-8">
              <Monitor size={38} className="mb-5 text-secondary" />

              <h3 className="text-xl font-bold text-primary">
                Remote Services
              </h3>

              <p className="mt-4 leading-relaxed text-muted">
                Access our professional services remotely,
                with communication, collaboration and
                project delivery through digital channels.
              </p>
            </article>

            <article className="rounded-2xl border border-border bg-white p-8">
              <MapPin size={38} className="mb-5 text-secondary" />

              <h3 className="text-xl font-bold text-primary">
                Onsite Services
              </h3>

              <p className="mt-4 leading-relaxed text-muted">
                Request face-to-face consultations and onsite
                professional support where available and
                appropriate for your project.
              </p>
            </article>

          </div>
        </div>
      </section>

      {/* How it works */}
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
              A straightforward process from initial request
              to service delivery.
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
                    <Icon size={32} className="text-secondary" />

                    <span className="text-3xl font-bold text-slate-200">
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
          Have a Project in Mind?
        </h2>

        <p className="mx-auto mt-4 max-w-2xl leading-relaxed text-slate-200">
          Tell us what you need. We will review your
          requirements and discuss a suitable solution
          and quotation.
        </p>

        <div className="mt-8 flex flex-wrap justify-center gap-4">

          <Link
            href="/services/request"
            className="inline-flex items-center gap-2 rounded-lg bg-white px-6 py-3 font-semibold text-primary hover:bg-slate-100"
          >
            Request a Service
            <ArrowRight size={18} />
          </Link>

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
