import type { Metadata } from "next";
import Image from "next/image";
import Link from "next/link";
import { getPublicCatalogue, type PublicCohort } from "@/lib/academy/public";
import { featuredAcademyCourses } from "@/lib/academy/featured-courses";
import type { preIntakeCourses } from "@/lib/academy/pre-intake";
import PublicCourseCard from "@/components/academy/PublicCourseCard";
import { WhatsAppLink } from "@/components/services/WhatsAppLink";
import PageHeader from "@/components/ui/PageHeader";

import {
  BarChart3,
  Code2,
  BrainCircuit,
  Database,
  Laptop,
  GraduationCap,
  Monitor,
  Users,
  ArrowRight,
  ShieldCheck,
  Globe,
  Palette,
} from "lucide-react";

export const metadata: Metadata = {
  title: "Bynatek Academy",
  description:
    "Develop practical technology skills through Bynatek Academy's training programmes in data analytics, programming, cybersecurity, web development, product design, artificial intelligence and digital skills.",
};

const whatsappMessage = "Hi Bynatek, I’d like to ask about Academy courses or enrolment.";

type PlannedCourse = {
  title: string;
  icon: typeof BarChart3;
  duration?: string;
  applicationSlug?: keyof typeof preIntakeCourses;
  fees?: ReadonlyArray<{ format: string; amount: string }>;
};

const applicationIcons = {
  "computer-essentials": Laptop,
  "data-analysis-excel-power-bi-sql": BarChart3,
  "data-analysis-excel-python": BarChart3,
  "data-science-python": Code2,
  "programming-fundamentals-python": Code2,
  "cybersecurity-ethical-hacking": ShieldCheck,
  "front-end-web-development": Globe,
  "ui-ux-product-design": Palette,
} satisfies Record<keyof typeof preIntakeCourses, typeof BarChart3>;

const plannedCourses: PlannedCourse[] = [
  ...featuredAcademyCourses.map((course) => ({
    ...course,
    icon: applicationIcons[course.applicationSlug],
  })),
  { title: "Business Intelligence with Power BI", icon: BarChart3 },
  { title: "SQL for Data Analysis", icon: Database },
  { title: "Practical AI and Machine Learning", icon: BrainCircuit },
  { title: "AI for Business and Research", icon: BrainCircuit },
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
        image={{ src: "/images/academy-workshop.webp", alt: "An instructor working with adult learners in a computer classroom" }}
        description="Develop practical, in-demand technology skills through structured learning and hands-on training programmes."
      >
        <div className="mt-7 flex flex-wrap gap-3">
          <Link
            href="#courses"
            className="inline-flex items-center gap-2 rounded-lg bg-white px-6 py-3 font-semibold text-primary hover:bg-slate-100"
          >
            Browse courses
            <ArrowRight size={18} aria-hidden="true" />
          </Link>
          <Link href="/academy/verify-certificate" className="inline-flex items-center gap-2 rounded-lg border border-white/50 px-6 py-3 font-semibold hover:bg-white/10">Verify a certificate</Link>
          <WhatsAppLink
            message={whatsappMessage}
            label="Questions? Message us"
            className="inline-flex items-center gap-2 rounded-lg border border-white/50 px-6 py-3 font-semibold hover:bg-white/10"
          />
        </div>
      </PageHeader>

      {[
        {
          id: "courses",
          heading: "Open for applications",
          description: "Apply online before intake dates are set. We’ll confirm the schedule and payment details on WhatsApp.",
          courses: plannedCourses.filter(course => course.applicationSlug),
        },
        {
          id: "planned-courses",
          heading: "More Academy courses",
          description: "These courses will open for applications in a later intake.",
          courses: plannedCourses.filter(course => !course.applicationSlug),
        },
      ].map(({ id, heading, description, courses }) => (
        <section key={id} id={id} className="scroll-mt-40 bg-background py-16">
          <div className="mx-auto max-w-7xl px-6 lg:px-8">
            <h2 className="text-3xl font-bold text-primary sm:text-4xl">{heading}</h2>
            <p className="mb-8 mt-4 text-muted">{description}</p>
            <div className="grid gap-6 sm:grid-cols-2 xl:grid-cols-4">
              {courses.map(({ title, icon: Icon, duration, fees, applicationSlug }) => (
                <article key={title} className="brand-card interactive-card flex flex-col">
                  <div className="mb-5 w-fit rounded-xl bg-primary/10 p-4">
                    <Icon size={30} className="text-primary" aria-hidden="true" />
                  </div>
                  <h3 className="mb-4 text-lg font-bold text-primary">{title}</h3>
                  {duration && <p className="mb-3 text-sm text-muted">{duration}</p>}
                  {fees && (
                    <dl className="mb-5 space-y-2 text-sm">
                      {fees.map(({ format, amount }) => (
                        <div key={format} className="flex justify-between gap-3">
                          <dt>{format}</dt>
                          <dd className="font-semibold text-primary">{amount}</dd>
                        </div>
                      ))}
                    </dl>
                  )}
                  {applicationSlug && (
                    <Link
                      href={`/academy/apply/${applicationSlug}`}
                      aria-label={`View course details for ${title}`}
                      className="brand-action brand-action-primary mt-auto self-start"
                    >
                      View course details
                    </Link>
                  )}
                </article>
              ))}
            </div>
          </div>
        </section>
      ))}

      {(unavailable || cohorts.length > 0) && (
        <section className="mx-auto max-w-7xl px-6 py-12 lg:px-8">
          <h2 className="mb-6 text-3xl font-bold text-primary">Scheduled intakes</h2>
          {unavailable ? (
            <p role="status" className="text-muted">Scheduled intakes are temporarily unavailable.</p>
          ) : (
            <div className="grid gap-6 md:grid-cols-2 lg:grid-cols-3">
              {cohorts.map(cohort => <PublicCourseCard key={cohort.cohort_id} cohort={cohort} />)}
            </div>
          )}
        </section>
      )}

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

          <figure className="mx-auto mb-10 max-w-2xl overflow-hidden rounded-2xl border border-border bg-background">
            <Image
              src="/images/academy-classroom.webp"
              alt="Learners seated at desktop computers in a classroom."
              width={1440}
              height={1080}
              sizes="(max-width: 720px) calc(100vw - 48px), 672px"
              className="h-auto w-full"
            />
            <figcaption className="px-4 py-3 text-sm text-muted">
              An in-person training session
            </figcaption>
          </figure>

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