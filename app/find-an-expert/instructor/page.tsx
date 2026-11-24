
import type { Metadata } from "next";
import ExpertPage from "@/components/expert/ExpertPage";

export const metadata: Metadata = {
  title: "Find an Instructor",
  description:
    "Request instructors for corporate training, technology bootcamps, workshops and educational programmes.",
};

export default function FindInstructorPage() {
  return (
    <ExpertPage
      title="Find an Instructor"
      description="Request suitable instructors for professional training, workshops and organisational learning programmes."
      heading="Professional Instructors for Your Training Needs"
      introduction="Bynatek helps businesses, educational institutions and organisations identify suitable instructors based on their training objectives, preferred delivery method and programme requirements."
      features={[
        "Data analytics and business intelligence",
        "Python, data science and artificial intelligence",
        "Cybersecurity and cloud computing",
        "Software development and digital skills",
        "Corporate training and professional workshops",
        "Other specialised training requirements",
      ]}
      requirements={[
        "Training subject or skill required",
        "Expected number of participants",
        "Training duration and preferred dates",
        "Online or onsite delivery preference",
        "Learning objectives and expected outcomes",
        "Estimated budget, if available",
      ]}
      notice="Instructor availability, qualifications, fees and delivery arrangements are subject to review and confirmation by Bynatek."
      formTitle="Request an Instructor"
    />
  );
}
