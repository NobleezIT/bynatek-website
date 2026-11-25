
import type { Metadata } from "next";
import Image from "next/image";
import Link from "next/link";
import PageHeader from "@/components/ui/PageHeader";

import {
  Target,
  Eye,
  Lightbulb,
  ShieldCheck,
  Handshake,
  TrendingUp,
  ArrowRight,
} from "lucide-react";

export const metadata: Metadata = {
  title: "About Us",
  description:
    "Learn about Bynatek Digital Limited, our mission, vision, values and commitment to technology education and digital solutions.",
};

const values = [
  {
    title: "Integrity",
    description:
      "We value honesty, transparency and accountability in our professional relationships.",
    icon: ShieldCheck,
  },
  {
    title: "Innovation",
    description:
      "We embrace technology and creative thinking to solve practical challenges.",
    icon: Lightbulb,
  },
  {
    title: "Excellence",
    description:
      "We strive to deliver quality learning experiences and professional services.",
    icon: TrendingUp,
  },
  {
    title: "Collaboration",
    description:
      "We believe meaningful progress comes from working together and sharing expertise.",
    icon: Handshake,
  },
];

export default function AboutPage() {
  return (
    <main>

      <PageHeader
        title="About Us"
        description="Discover who we are, what we stand for and how we help individuals and businesses thrive through technology."
      />

      {/* Company introduction */}
      <section className="bg-white py-20">
        <div className="mx-auto grid max-w-7xl items-center gap-12 px-6 lg:grid-cols-2 lg:px-8">

          <div>
            <span className="text-sm font-bold uppercase tracking-widest text-secondary">
              Our Company
            </span>

            <h2 className="mt-4 text-3xl font-bold leading-tight text-primary sm:text-4xl">
              Building Skills. Delivering Solutions.
              Creating Opportunities.
            </h2>

            <p className="mt-6 leading-relaxed text-muted">
              Bynatek Digital Limited is a Nigerian technology
              and digital solutions company providing technology
              education, professional services and practical
              technical solutions to individuals, businesses
              and organisations.
            </p>

            <p className="mt-4 leading-relaxed text-muted">
              Our approach combines practical learning,
              professional expertise and technology to address
              real-world challenges and support sustainable
              digital growth.
            </p>

            <p className="mt-4 leading-relaxed text-muted">
              Through our Academy, Professional Services,
              IT Solutions and expert matching services,
              we aim to make technology and skilled
              professionals more accessible.
            </p>
          </div>

          <div className="flex flex-col items-center justify-center rounded-2xl border border-border bg-background p-8 text-center">

            <Image
              src="/images/bynatek-logo.png"
              alt="Bynatek Digital Limited"
              width={300}
              height={300}
              className="object-contain"
            />

            <p className="text-lg font-bold text-primary">
              Technology. Learning. Solutions.
            </p>

          </div>
        </div>
      </section>

      {/* Mission and vision */}
      <section className="bg-background py-20">
        <div className="mx-auto grid max-w-7xl gap-6 px-6 md:grid-cols-2 lg:px-8">

          <article className="rounded-2xl border border-border bg-white p-8 shadow-sm">

            <div className="mb-6 inline-flex rounded-xl bg-primary/10 p-4">
              <Target size={36} className="text-primary" />
            </div>

            <h2 className="text-2xl font-bold text-primary">
              Our Mission
            </h2>

            <p className="mt-4 leading-relaxed text-muted">
              To make technology education, professional
              expertise and practical digital solutions more
              accessible to individuals and businesses.
            </p>

          </article>

          <article className="rounded-2xl border border-border bg-white p-8 shadow-sm">

            <div className="mb-6 inline-flex rounded-xl bg-primary/10 p-4">
              <Eye size={36} className="text-primary" />
            </div>

            <h2 className="text-2xl font-bold text-primary">
              Our Vision
            </h2>

            <p className="mt-4 leading-relaxed text-muted">
              To become a trusted technology and digital
              solutions platform connecting people,
              businesses and skilled professionals across
              Nigeria and beyond.
            </p>

          </article>

        </div>
      </section>

      {/* Core values */}
      <section className="bg-white py-20">
        <div className="mx-auto max-w-7xl px-6 lg:px-8">

          <div className="mx-auto mb-12 max-w-2xl text-center">

            <span className="text-sm font-bold uppercase tracking-widest text-secondary">
              What We Believe
            </span>

            <h2 className="mt-4 text-3xl font-bold text-primary sm:text-4xl">
              Our Core Values
            </h2>

            <p className="mt-4 text-muted">
              The principles that guide our work and
              professional relationships.
            </p>

          </div>

          <div className="grid gap-6 sm:grid-cols-2 lg:grid-cols-4">

            {values.map((value) => {
              const Icon = value.icon;

              return (
                <article
                  key={value.title}
                  className="rounded-xl border border-border p-6 transition-shadow hover:shadow-md"
                >
                  <Icon
                    size={32}
                    className="mb-5 text-secondary"
                  />

                  <h3 className="text-xl font-bold text-primary">
                    {value.title}
                  </h3>

                  <p className="mt-3 text-sm leading-relaxed text-muted">
                    {value.description}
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
          Let&apos;s Build Something Meaningful
        </h2>

        <p className="mx-auto mt-4 max-w-2xl leading-relaxed text-slate-200">
          Whether you want to learn a new skill, improve
          your business or solve a technology challenge,
          Bynatek is here to help.
        </p>

        <div className="mt-8 flex flex-wrap justify-center gap-4">

          <Link
            href="/#services"
            className="inline-flex items-center gap-2 rounded-lg bg-white px-6 py-3 font-semibold text-primary hover:bg-slate-100"
          >
            Explore Our Services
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
