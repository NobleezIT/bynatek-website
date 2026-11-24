
import Link from "next/link";
import PageHeader from "@/components/ui/PageHeader";
import {
  CheckCircle2,
  ArrowLeft,
  Info,
} from "lucide-react";

type ExpertPageProps = {
  title: string;
  description: string;
  heading: string;
  introduction: string;
  features: string[];
  requirements: string[];
  notice: string;
  formTitle: string;
};

export default function ExpertPage({
  title,
  description,
  heading,
  introduction,
  features,
  requirements,
  notice,
  formTitle,
}: ExpertPageProps) {
  return (
    <main>
      <PageHeader
        title={title}
        description={description}
      />

      <section className="bg-white py-16">
        <div className="mx-auto max-w-7xl px-6 lg:px-8">

          <Link
            href="/find-an-expert"
            className="mb-10 inline-flex items-center gap-2 text-sm font-semibold text-primary hover:text-secondary"
          >
            <ArrowLeft size={18} />
            Back to Find an Expert
          </Link>

          <div className="grid items-start gap-12 lg:grid-cols-2">

            {/* Information */}
            <div>
              <h2 className="text-3xl font-bold text-primary">
                {heading}
              </h2>

              <p className="mt-5 leading-relaxed text-muted">
                {introduction}
              </p>

              <h3 className="mt-8 text-xl font-bold text-primary">
                Areas and Opportunities
              </h3>

              <ul className="mt-5 space-y-4">
                {features.map((feature) => (
                  <li
                    key={feature}
                    className="flex items-start gap-3"
                  >
                    <CheckCircle2
                      size={20}
                      className="mt-0.5 shrink-0 text-secondary"
                    />
                    <span>{feature}</span>
                  </li>
                ))}
              </ul>

              <h3 className="mt-8 text-xl font-bold text-primary">
                What You Will Need
              </h3>

              <ul className="mt-5 list-disc space-y-3 pl-5 text-muted">
                {requirements.map((requirement) => (
                  <li key={requirement}>
                    {requirement}
                  </li>
                ))}
              </ul>

              <div className="mt-8 flex items-start gap-3 rounded-xl border border-blue-200 bg-blue-50 p-5">
                <Info
                  size={22}
                  className="shrink-0 text-primary"
                />

                <p className="text-sm leading-relaxed text-primary">
                  {notice}
                </p>
              </div>
            </div>

            {/* Future form area */}
            <div className="rounded-2xl border border-border bg-background p-7 sm:p-8">

              <h2 className="text-2xl font-bold text-primary">
                {formTitle}
              </h2>

              <p className="mt-4 leading-relaxed text-muted">
                Our online request and application system
                is currently being prepared.
              </p>

              <p className="mt-4 text-sm text-muted">
                Online submissions are not yet available.
              </p>

              <Link
                href="/contact"
                className="mt-6 inline-flex rounded-lg bg-primary px-6 py-3 font-semibold text-white hover:bg-navy"
              >
                Make a General Enquiry
              </Link>

            </div>

          </div>
        </div>
      </section>
    </main>
  );
}
