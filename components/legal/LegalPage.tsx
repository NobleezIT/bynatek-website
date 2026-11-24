
import Link from "next/link";
import PageHeader from "@/components/ui/PageHeader";
import { company, contactLinks } from "@/lib/company";
import { FileText, Mail } from "lucide-react";

type PolicySection = {
  id: string;
  title: string;
  paragraphs?: string[];
  items?: string[];
};

type LegalPageProps = {
  title: string;
  description: string;
  sections: PolicySection[];
};

export default function LegalPage({
  title,
  description,
  sections,
}: LegalPageProps) {
  return (
    <main>
      <PageHeader
        title={title}
        description={description}
      />

      <section className="bg-background py-16">
        <div className="mx-auto grid max-w-7xl items-start gap-10 px-6 lg:grid-cols-[280px_1fr] lg:px-8">

          {/* Table of contents */}
          <aside className="rounded-xl border border-border bg-white p-6 lg:sticky lg:top-44">

            <div className="mb-5 flex items-center gap-3">
              <FileText
                size={22}
                className="text-secondary"
              />

              <h2 className="font-bold text-primary">
                Table of Contents
              </h2>
            </div>

            <nav aria-label="Policy sections">
              <ul className="space-y-3">
                {sections.map((section, index) => (
                  <li key={section.id}>
                    <a
                      href={`#${section.id}`}
                      className="text-sm leading-relaxed text-muted hover:text-secondary"
                    >
                      {index + 1}. {section.title}
                    </a>
                  </li>
                ))}
              </ul>
            </nav>

          </aside>

          {/* Policy content */}
          <article className="rounded-2xl border border-border bg-white p-6 shadow-sm sm:p-10">

            <div className="mb-8 rounded-lg border border-blue-200 bg-blue-50 p-4">
              <p className="text-sm font-semibold text-primary">
                Policy status: Development Draft
              </p>

              <p className="mt-2 text-sm text-muted">
                This policy is subject to review and
                finalisation before the public launch
                of the website.
              </p>
            </div>

            {sections.map((section, index) => (
              <section
                key={section.id}
                id={section.id}
                className="scroll-mt-44 border-b border-border py-8 last:border-b-0"
              >
                <h2 className="text-xl font-bold text-primary sm:text-2xl">
                  {index + 1}. {section.title}
                </h2>

                {section.paragraphs?.map((paragraph, i) => (
                  <p
                    key={i}
                    className="mt-4 leading-relaxed text-foreground"
                  >
                    {paragraph}
                  </p>
                ))}

                {section.items && (
                  <ul className="mt-5 list-disc space-y-3 pl-6 leading-relaxed text-foreground">
                    {section.items.map((item, i) => (
                      <li key={i}>{item}</li>
                    ))}
                  </ul>
                )}
              </section>
            ))}

            {/* Contact information */}
            <div className="mt-10 rounded-xl bg-background p-6">

              <Mail
                size={28}
                className="mb-4 text-secondary"
              />

              <h2 className="text-xl font-bold text-primary">
                Questions About This Policy?
              </h2>

              <p className="mt-3 leading-relaxed text-muted">
                Contact {company.name} for enquiries
                regarding this policy.
              </p>

              <a
                href={contactLinks.email}
                className="mt-4 block break-all font-semibold text-secondary hover:text-primary"
              >
                {company.email}
              </a>

              <Link
                href="/contact"
                className="mt-5 inline-flex rounded-lg bg-primary px-5 py-3 text-sm font-semibold text-white hover:bg-navy"
              >
                Contact Us
              </Link>

            </div>

          </article>

        </div>
      </section>
    </main>
  );
}
