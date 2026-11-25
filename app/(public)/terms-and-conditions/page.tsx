
import type { Metadata } from "next";
import LegalPage from "@/components/legal/LegalPage";

export const metadata: Metadata = {
  title: "Terms and Conditions",
  description:
    "Review the proposed terms governing Bynatek Digital Limited's website and services.",
};

const sections = [
  {
    id: "introduction",
    title: "Introduction",
    paragraphs: [
      "These terms describe the proposed conditions governing the use of Bynatek Digital Limited's website and services.",
      "Specific engagements may be subject to additional written agreements, quotations and service-specific conditions.",
    ],
  },
  {
    id: "scope",
    title: "Scope of Services",
    items: [
      "Technology education and professional training.",
      "Data analytics and research data support.",
      "Business registration assistance and consultancy.",
      "IT support and digital solutions.",
      "Managed instructor and private tutor matching.",
      "Educational resources and informational content.",
    ],
  },
  {
    id: "website-use",
    title: "Acceptable Website Use",
    items: [
      "Provide accurate information when submitting requests.",
      "Use the website for lawful purposes.",
      "Respect intellectual property and privacy rights.",
      "Do not attempt unauthorised access to website systems.",
      "Do not submit fraudulent, misleading or harmful content.",
    ],
  },
  {
    id: "course-enrolment",
    title: "Course Registration and Enrolment",
    paragraphs: [
      "Submitting a course registration does not automatically confirm enrolment.",
      "Enrolment is subject to course availability, applicable requirements and confirmation of payment where required.",
      "Course schedules, delivery methods, fees and other relevant conditions will be communicated before enrolment is confirmed.",
    ],
  },
  {
    id: "professional-services",
    title: "Professional Services and IT Solutions",
    paragraphs: [
      "Service requests are subject to assessment and acceptance by Bynatek.",
      "The scope of work, deliverables, estimated timelines, pricing and payment conditions should be agreed before work begins.",
      "Changes to an agreed scope may require a revised quotation and customer approval.",
    ],
  },
  {
    id: "expert-matching",
    title: "Expert Matching",
    paragraphs: [
      "Bynatek operates a managed matching model through which customer requirements are reviewed and suitable professionals may be proposed.",
      "Submitting a request does not guarantee that a suitable instructor or tutor will be available.",
      "Engagements are subject to professional screening, customer approval and agreed service conditions.",
    ],
  },
  {
    id: "professional-applications",
    title: "Instructor and Tutor Applications",
    paragraphs: [
      "Professional applicants must provide accurate information concerning their qualifications, experience and availability.",
      "Approval into the professional network does not guarantee employment or a minimum number of assignments.",
      "Professional fees, commission arrangements, responsibilities and payout conditions will be established through separate engagement agreements.",
    ],
  },
  {
    id: "payments",
    title: "Payments and Verification",
    paragraphs: [
      "Customers will receive authorised payment instructions for confirmed services or enrolments.",
      "Payments made through bank transfer are subject to verification against actual transaction records.",
      "A payment receipt or transaction reference alone does not constitute confirmation of payment.",
      "Payment handling and professional payout arrangements will be finalised in accordance with applicable requirements before launch.",
    ],
  },
  {
    id: "refunds",
    title: "Cancellations and Refunds",
    paragraphs: [
      "Cancellation and refund conditions may vary depending on the nature of the course, service or professional engagement.",
      "Applicable cancellation deadlines, refund eligibility and treatment of work already completed must be communicated before payment.",
      "Nothing in these terms is intended to remove mandatory consumer rights under applicable law.",
    ],
  },
  {
    id: "customer-responsibilities",
    title: "Customer Responsibilities",
    items: [
      "Provide accurate and sufficient project requirements.",
      "Communicate relevant changes promptly.",
      "Provide necessary authorisation for agreed technical work.",
      "Respect professional conduct and agreed engagement conditions.",
      "Coordinate appropriate supervision for services involving minors.",
    ],
  },
  {
    id: "intellectual-property",
    title: "Intellectual Property",
    paragraphs: [
      "Website content, branding and training materials are subject to applicable intellectual property rights.",
      "Ownership and permitted use of custom project deliverables will be established in the relevant service agreement.",
      "Third-party materials remain subject to their respective licences and ownership rights.",
    ],
  },
  {
    id: "service-limitations",
    title: "Service Limitations",
    paragraphs: [
      "Service outcomes may depend on customer requirements, available information, technical conditions and other relevant circumstances.",
      "Bynatek does not guarantee employment, academic grades, business profitability or specific outcomes from training and consultancy services.",
      "Any applicable limitations of liability must comply with mandatory legal and consumer protection requirements.",
    ],
  },
  {
    id: "complaints",
    title: "Complaints and Dispute Resolution",
    paragraphs: [
      "Customers and professionals may raise concerns through Bynatek's official communication channels.",
      "Complaints should be reviewed fairly, with appropriate efforts to resolve disagreements.",
      "These procedures do not restrict any statutory complaint or legal remedies available to the parties.",
    ],
  },
  {
    id: "applicable-law",
    title: "Applicable Law",
    paragraphs: [
      "The final terms will be governed by applicable laws of the Federal Republic of Nigeria, subject to mandatory legal protections and any relevant jurisdictional requirements.",
    ],
  },
];

export default function TermsAndConditionsPage() {
  return (
    <LegalPage
      title="Terms and Conditions"
      description="Review the proposed conditions governing the use of Bynatek's website, training programmes and professional services."
      sections={sections}
    />
  );
}
