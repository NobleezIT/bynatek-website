
import type { Metadata } from "next";
import ExpertPage from "@/components/expert/ExpertPage";

export const metadata: Metadata = {
  title: "Find a Private Tutor",
  description:
    "Request personalised academic and technology learning support through Bynatek.",
};

export default function FindPrivateTutorPage() {
  return (
    <ExpertPage
      title="Find a Private Tutor"
      description="Access personalised learning support based on educational needs, learning objectives and skill level."
      heading="Personalised Learning Support"
      introduction="Bynatek helps learners and families identify suitable tutors for academic subjects, technology skills and individual learning requirements."
      features={[
        "Primary and secondary school subjects",
        "Mathematics and science",
        "Computer literacy and digital skills",
        "Programming and technology education",
        "Adult learning and professional skills",
        "Individual or small-group learning",
      ]}
      requirements={[
        "Subject or skill required",
        "Learner's educational level",
        "Learning objectives",
        "Preferred lesson frequency",
        "Online or supervised onsite learning preference",
        "Parent or guardian coordination for minors",
      ]}
      notice="Requests involving learners under 18 must be coordinated by a parent or legal guardian. Appropriate screening, supervision and safeguarding arrangements are required before lessons begin."
      formTitle="Request a Private Tutor"
    />
  );
}
