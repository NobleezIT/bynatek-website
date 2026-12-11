
import type { Metadata } from "next";
import LegalPage from "@/components/legal/LegalPage";

export const metadata: Metadata = {
  title: "Safeguarding Policy",
  description:
    "Learn about Bynatek's proposed learner protection, professional conduct and safeguarding requirements.",
};

const sections = [
  {
    id: "commitment",
    title: "Our Safeguarding Commitment",
    paragraphs: [
      "Bynatek Digital Limited is committed to establishing appropriate safeguarding procedures for its training activities and enquiries about tutoring and instructors.",
      "The safety, dignity and wellbeing of learners must be prioritised throughout professional engagements.",
    ],
  },
  {
    id: "scope",
    title: "Scope of This Policy",
    paragraphs: [
      "This policy applies to instructors, tutors, administrators and other professionals involved in learning arrangements coordinated by Bynatek.",
      "Additional safeguards apply to engagements involving learners under 18.",
    ],
  },
  {
    id: "professional-screening",
    title: "Professional Screening",
    paragraphs: [
      "Professionals must undergo appropriate screening before being approved for relevant learning engagements.",
    ],
    items: [
      "Identity verification.",
      "Review of relevant qualifications.",
      "Assessment of professional experience.",
      "Professional reference checks.",
      "Appropriate background checks where lawful and available.",
      "Acceptance of safeguarding and professional conduct requirements.",
    ],
  },
  {
    id: "parental-involvement",
    title: "Parent and Guardian Involvement",
    items: [
      "Requests involving minors must be coordinated by a parent or legal guardian.",
      "Parents or guardians must approve learning arrangements before lessons begin.",
      "Parents or guardians must be informed about lesson schedules and delivery methods.",
      "Appropriate adult supervision and oversight must be maintained.",
      "Changes to learning arrangements require appropriate approval.",
    ],
  },
  {
    id: "professional-conduct",
    title: "Professional Conduct",
    paragraphs: [
      "Instructors and tutors must maintain appropriate professional boundaries and treat learners with respect.",
    ],
    items: [
      "Use respectful and age-appropriate communication.",
      "Avoid harassment, discrimination and intimidation.",
      "Maintain appropriate professional boundaries.",
      "Avoid unauthorised private communication with minors.",
      "Do not request unnecessary personal information.",
      "Report safeguarding concerns through appropriate channels.",
    ],
  },
  {
    id: "online-learning",
    title: "Online Learning Safety",
    items: [
      "Use approved communication and learning platforms.",
      "Ensure parents or guardians are informed about online learning arrangements involving minors.",
      "Maintain appropriate parental access and oversight.",
      "Do not record lessons without appropriate authorisation.",
      "Protect learner information and access credentials.",
      "Avoid unauthorised private messaging and social media contact with minors.",
    ],
  },
  {
    id: "onsite-learning",
    title: "Onsite Learning Safety",
    paragraphs: [
      "Onsite learning arrangements involving minors must take place in suitable environments approved by a parent or legal guardian.",
    ],
    items: [
      "Maintain appropriate adult supervision.",
      "Avoid isolated or unsupervised arrangements.",
      "Agree lesson locations and schedules in advance.",
      "Respect established safety and professional conduct requirements.",
      "Report unexpected changes or safety concerns promptly.",
    ],
  },
  {
    id: "learner-information",
    title: "Protection of Learner Information",
    paragraphs: [
      "Information concerning learners must be handled responsibly and limited to legitimate educational and administrative purposes.",
      "Images, recordings and personal information must not be published or shared without appropriate authorisation and applicable legal safeguards.",
    ],
  },
  {
    id: "reporting",
    title: "Reporting Safeguarding Concerns",
    paragraphs: [
      "Learners, parents, guardians and professionals should be able to report safeguarding concerns without fear of retaliation.",
      "Concerns may be communicated through Bynatek's official contact channels. A designated safeguarding reporting procedure will be established before tutoring services are launched.",
      "Where someone faces immediate danger, appropriate emergency services or child protection authorities should be contacted without delay.",
    ],
  },
  {
    id: "response",
    title: "Responding to Concerns",
    paragraphs: [
      "Safeguarding concerns must be taken seriously and handled promptly, sensitively and with appropriate confidentiality.",
    ],
    items: [
      "Prioritise the immediate safety of affected learners.",
      "Document concerns securely.",
      "Restrict access to sensitive information.",
      "Suspend relevant engagements where necessary to protect learners.",
      "Refer concerns to appropriate authorities where required.",
      "Review safeguarding procedures following incidents.",
    ],
  },
  {
    id: "accountability",
    title: "Accountability and Review",
    paragraphs: [
      "Professionals who fail to comply with safeguarding requirements may be suspended or removed from the professional network.",
      "Bynatek will establish designated safeguarding responsibilities, reporting procedures and periodic policy reviews before launching services involving minors.",
    ],
  },
];

export default function SafeguardingPolicyPage() {
  return (
    <LegalPage
      title="Safeguarding Policy"
      description="Our proposed framework for learner protection, responsible professional conduct and safe learning arrangements."
      sections={sections}
    />
  );
}
