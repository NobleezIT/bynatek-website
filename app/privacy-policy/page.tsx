
import type { Metadata } from "next";
import LegalPage from "@/components/legal/LegalPage";

export const metadata: Metadata = {
  title: "Privacy Policy",
  description:
    "Learn how Bynatek Digital Limited intends to collect, process and protect personal information.",
};

const sections = [
  {
    id: "introduction",
    title: "Introduction",
    paragraphs: [
      "Bynatek Digital Limited respects the privacy of individuals who interact with its website, training programmes, professional services and expert matching platform.",
      "This policy describes the intended handling of personal information in connection with our services.",
    ],
  },
  {
    id: "information-collected",
    title: "Information We Collect",
    paragraphs: [
      "Depending on the service requested, we may collect information necessary to communicate with customers and administer our services.",
    ],
    items: [
      "Names and contact information.",
      "Course registration and learning requirements.",
      "Professional service and IT support requests.",
      "Instructor qualifications and professional experience.",
      "Payment references and transaction records.",
      "General enquiries and customer communications.",
      "Technical information necessary for website security and operation.",
    ],
  },
  {
    id: "information-use",
    title: "How We Use Information",
    items: [
      "Responding to enquiries and service requests.",
      "Managing course registrations and enrolments.",
      "Preparing quotations and coordinating service delivery.",
      "Reviewing professional applications and matching requests.",
      "Verifying payments and maintaining financial records.",
      "Maintaining website security and preventing misuse.",
      "Meeting applicable legal and regulatory obligations.",
    ],
  },
  {
    id: "lawful-processing",
    title: "Lawful Processing",
    paragraphs: [
      "Personal information will be processed on an appropriate lawful basis under applicable data protection legislation.",
      "Depending on the circumstances, processing may be necessary for contractual arrangements, legal obligations, legitimate interests or valid consent.",
    ],
  },
  {
    id: "information-sharing",
    title: "Information Sharing",
    paragraphs: [
      "Information may be shared with authorised personnel, approved service professionals and technology providers where necessary for legitimate service delivery.",
      "Only information reasonably necessary for the relevant purpose should be shared. Personal information will not be sold.",
    ],
  },
  {
    id: "data-security",
    title: "Data Security",
    paragraphs: [
      "Bynatek intends to implement appropriate technical and organisational measures to protect personal information against unauthorised access, disclosure, alteration and loss.",
    ],
    items: [
      "Restricted administrative access.",
      "Secure authentication and access controls.",
      "Appropriate database and storage security.",
      "Monitoring and incident response procedures.",
      "Regular review of security arrangements.",
    ],
  },
  {
    id: "data-retention",
    title: "Data Retention",
    paragraphs: [
      "Personal information should be retained only for as long as reasonably necessary for its stated purpose, contractual requirements and applicable legal obligations.",
      "Specific retention periods will be established before production deployment.",
    ],
  },
  {
    id: "individual-rights",
    title: "Your Data Protection Rights",
    paragraphs: [
      "Subject to applicable law and relevant exceptions, individuals may exercise rights concerning their personal information.",
    ],
    items: [
      "Request access to personal information.",
      "Request correction of inaccurate information.",
      "Request deletion where applicable.",
      "Object to or request restriction of certain processing.",
      "Withdraw consent where processing relies on consent.",
      "Request data portability where applicable.",
      "Submit complaints to the appropriate data protection authority.",
    ],
  },
  {
    id: "children-privacy",
    title: "Children and Learner Privacy",
    paragraphs: [
      "Services involving learners under 18 must be coordinated through a parent or legal guardian.",
      "Information concerning minors should be limited to what is necessary for appropriate learning arrangements. Direct contact details and unnecessary sensitive information concerning minors should not be collected through public request forms.",
    ],
  },
  {
    id: "cookies",
    title: "Cookies and Website Technologies",
    paragraphs: [
      "The website may use essential technologies necessary for functionality, authentication and security.",
      "Any future analytics, advertising or non-essential tracking technologies will be assessed for applicable disclosure and consent requirements before implementation.",
    ],
  },
  {
    id: "third-party-services",
    title: "Third-Party Services",
    paragraphs: [
      "The website may rely on third-party hosting, database, communication and other technology providers.",
      "Relevant providers, processing arrangements and international data transfer safeguards will be documented before launch.",
    ],
  },
  {
    id: "policy-updates",
    title: "Changes to This Policy",
    paragraphs: [
      "This policy may be updated to reflect changes in services, technology, operational procedures or applicable legal requirements.",
      "The final published policy will include an effective date and appropriate information about material changes.",
    ],
  },
];

export default function PrivacyPolicyPage() {
  return (
    <LegalPage
      title="Privacy Policy"
      description="Understand how Bynatek Digital Limited intends to handle and protect personal information."
      sections={sections}
    />
  );
}
