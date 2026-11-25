
import type { Metadata } from "next";
import ExpertPage from "@/components/expert/ExpertPage";

export const metadata: Metadata = {
  title: "Become an Instructor",
  description:
    "Apply to join Bynatek's professional network of instructors, trainers and tutors.",
};

export default function BecomeInstructorPage() {
  return (
    <ExpertPage
      title="Become an Instructor"
      description="Share your knowledge and apply to join Bynatek's network of instructors, trainers and tutors."
      heading="Turn Your Expertise into Opportunities"
      introduction="Bynatek aims to connect skilled professionals with relevant teaching and training opportunities through a managed professional network."
      features={[
        "Technology and digital skills training",
        "Academic tutoring",
        "Corporate training programmes",
        "Professional workshops and bootcamps",
        "Online and onsite engagements",
        "Opportunities aligned with your expertise",
      ]}
      requirements={[
        "Relevant educational or professional qualifications",
        "Demonstrable subject expertise",
        "Teaching or training experience",
        "Professional CV and references",
        "Availability and delivery preferences",
        "Willingness to undergo appropriate screening",
      ]}
      notice="Submitting an application does not guarantee approval, employment or training assignments. Engagements are subject to screening, suitability, availability and agreed professional terms."
      formTitle="Instructor Application"
    />
  );
}
