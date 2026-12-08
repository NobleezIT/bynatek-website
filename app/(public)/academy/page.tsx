
import type { Metadata } from "next";
import Link from "next/link";
import { getPublicCatalogue, type PublicCohort } from "@/lib/academy/public";
import PublicCourseCard from "@/components/academy/PublicCourseCard";
import PageHeader from "@/components/ui/PageHeader";

import {
  BarChart3,
  Code2,
  BrainCircuit,
  Laptop,
  GraduationCap,
  Monitor,
  Users,
  ArrowRight,
  BookOpen,
} from "lucide-react";

export const metadata: Metadata = {
  title: "Bynatek Academy",
  description:
    "Develop practical technology skills through Bynatek Academy's training programmes in data analytics, programming, artificial intelligence and digital skills.",
};

const trainingAreas = [
  {
    title: "Data Analytics & Business Intelligence",
    description:
      "Develop practical skills in Microsoft Excel, SQL, Power BI and data visualisation.",
    icon: BarChart3,
  },
  {
    title: "Python & Data Science",
    description:
      "Learn programming, data processing, statistical analysis and machine learning.",
    icon: Code2,
  },
  {
    title: "Artificial Intelligence",
    description:
      "Explore artificial intelligence concepts, tools and practical applications.",
    icon: BrainCircuit,
  },
  {
    title: "Digital Skills",
    description:
      "Build essential computer and technology skills for personal and professional development.",
    icon: Laptop,
  },
];

const trainingMethods = [
  {
    title: "Online Training",
    description:
      "Participate in instructor-led training remotely.",
    icon: Monitor,
  },
  {
    title: "Physical Training",
    description:
      "Learn through face-to-face sessions and practical exercises.",
    icon: GraduationCap,
  },
  {
    title: "Corporate Training",
    description:
      "Tailored technology training for businesses and organisations.",
    icon: Users,
  },
];

export const dynamic = "force-dynamic";

export default async function AcademyPage() {
  let cohorts: PublicCohort[] = [];
  let unavailable = false;
  try { cohorts = await getPublicCatalogue(); } catch { unavailable = true; }
  return (
    <main>

      <PageHeader
        title="Bynatek Academy"
        description="Develop practical, in-demand technology skills through structured learning and hands-on training programmes."
      />

      {/* Available courses */}
      <section
        id="courses"
        className="scroll-mt-40 bg-white py-20"
      >
        <div className="mx-auto max-w-7xl px-6 lg:px-8">

          <div className="mb-10">
            <span className="text-sm font-bold uppercase tracking-widest text-secondary">
              Start Learning
            </span>

            <h2 className="mt-4 text-3xl font-bold text-primary sm:text-4xl">
              Available Courses
            </h2>

            <p className="mt-4 text-muted">
              Explore our currently available training
              programmes and find the right course for you.
            </p>
          </div>

          {unavailable ? <p role="status" className="rounded-xl border border-border p-6 text-muted">Courses are temporarily unavailable. Please try again later or <Link href="/contact" className="underline">contact us</Link>.</p> : cohorts.length > 0 ? <div className="grid gap-6 md:grid-cols-2 lg:grid-cols-3">{cohorts.map(cohort => <PublicCourseCard key={cohort.cohort_id} cohort={cohort} />)}</div> : (
          <div className="rounded-2xl border border-dashed border-slate-300 bg-background px-6 py-14 text-center">

            <BookOpen
              size={48}
              className="mx-auto text-secondary"
            />

            <h3 className="mt-5 text-xl font-bold text-primary">
              No Courses Currently Listed
            </h3>

            <p className="mx-auto mt-3 max-w-lg text-muted">
              New training programmes will be listed here
              when registration opens. Contact us for
              information about upcoming courses.
            </p>

            <Link
              href="/contact"
              className="mt-6 inline-flex items-center gap-2 rounded-lg bg-primary px-6 py-3 font-semibold text-white hover:bg-navy"
            >
              Make an Enquiry
              <ArrowRight size={18} />
            </Link>

          </div>
          )}
        </div>
      </section>

      {/* Training areas */}
      <section className="bg-background py-20">
        <div className="mx-auto max-w-7xl px-6 lg:px-8">

          <div className="mx-auto mb-12 max-w-2xl text-center">

            <span className="text-sm font-bold uppercase tracking-widest text-secondary">
              What You Can Learn
            </span>

            <h2 className="mt-4 text-3xl font-bold text-primary sm:text-4xl">
              Our Training Areas
            </h2>

            <p className="mt-4 text-muted">
              Explore the technology disciplines covered
              by Bynatek Academy.
            </p>

          </div>

          <div className="grid gap-6 sm:grid-cols-2 lg:grid-cols-4">

            {trainingAreas.map((area) => {
              const Icon = area.icon;

              return (
                <article
                  key={area.title}
                  className="rounded-2xl border border-border bg-white p-6 shadow-sm"
                >

                  <div className="mb-5 inline-flex rounded-xl bg-primary/10 p-4">
                    <Icon
                      size={30}
                      className="text-primary"
                    />
                  </div>

                  <h3 className="text-lg font-bold text-primary">
                    {area.title}
                  </h3>

                  <p className="mt-3 text-sm leading-relaxed text-muted">
                    {area.description}
                  </p>

                </article>
              );
            })}

          </div>
        </div>
      </section>

      {/* Training methods */}
      <section className="bg-white py-20">
        <div className="mx-auto max-w-7xl px-6 lg:px-8">

          <div className="mb-12 text-center">
            <h2 className="text-3xl font-bold text-primary sm:text-4xl">
              Flexible Learning Options
            </h2>

            <p className="mt-4 text-muted">
              Training designed around different learning
              and organisational needs.
            </p>
          </div>

          <div className="grid gap-6 md:grid-cols-3">

            {trainingMethods.map((method) => {
              const Icon = method.icon;

              return (
                <article
                  key={method.title}
                  className="rounded-xl border border-border p-8 text-center"
                >

                  <Icon
                    size={40}
                    className="mx-auto mb-5 text-secondary"
                  />

                  <h3 className="text-xl font-bold text-primary">
                    {method.title}
                  </h3>

                  <p className="mt-4 text-sm leading-relaxed text-muted">
                    {method.description}
                  </p>

                </article>
              );
            })}

          </div>
        </div>
      </section>

      {/* Private learning CTA */}
      <section className="bg-primary px-6 py-16 text-center text-white">

        <h2 className="text-3xl font-bold">
          Looking for Personalised Training?
        </h2>

        <p className="mx-auto mt-4 max-w-2xl leading-relaxed text-slate-200">
          Request a private tutor or instructor through
          Bynatek for your individual or organisational
          learning needs.
        </p>

        <Link
          href="/find-an-expert"
          className="mt-8 inline-flex items-center gap-2 rounded-lg bg-white px-6 py-3 font-semibold text-primary hover:bg-slate-100"
        >
          Find an Expert
          <ArrowRight size={18} />
        </Link>

      </section>

    </main>
  );
}
