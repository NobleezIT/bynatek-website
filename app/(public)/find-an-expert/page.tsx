import type { Metadata } from "next";
import PageHeader from "@/components/ui/PageHeader";
import { WhatsAppLink } from "@/components/services/WhatsAppLink";

export const metadata: Metadata = {
  title: "Find an Expert",
  description: "Enquire about training instructors and private tutors through Bynatek Digital Limited.",
};

export default function FindAnExpertPage() {
  return (
    <main>
      <PageHeader
        title="Find an Expert"
        image={{ src: "/images/tutor-session.webp", alt: "A tutor working with an adult learner" }}
        description="Tell us what you’d like to learn, your preferred schedule, and whether you need individual or group instruction."
      >
        <WhatsAppLink
          message="Hi Bynatek, I’d like to enquire about an instructor or private tutor."
          label="Request an instructor or tutor"
          className="mt-7 inline-flex items-center gap-2 rounded-lg bg-white px-6 py-3 font-semibold text-primary hover:bg-slate-100"
        />
      </PageHeader>
      <section className="mx-auto max-w-7xl px-6 py-12 lg:px-8">
        <h2 className="text-2xl font-bold text-primary">What to include</h2>
        <p className="mt-3 max-w-2xl leading-relaxed text-muted">
          Share the subject or skill you need help with, whether it’s for an individual or a group,
          and your preferred dates. If you have a preference for online or in-person sessions, include it too.
        </p>
      </section>
    </main>
  );
}
