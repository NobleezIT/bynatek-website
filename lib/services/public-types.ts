export const PUBLIC_SERVICE_ACTION = "service_request";
export const SERVICE_DEPARTMENTS = ["professional_services", "it_solutions"] as const;
export type PublicServiceDepartment = (typeof SERVICE_DEPARTMENTS)[number];

export const SERVICE_PROMPTS = {
  "data-analytics": "What data or reporting outcome do you need?",
  "research-support": "What stage is your research at, and what technical guidance do you need?",
  "business-registration": "What kind of business are you looking to register?",
  "business-consultancy": "What business challenge would you like help with?",
  "computer-support": "What device or software is affected?",
  networking: "What network or connectivity problem are you experiencing?",
  "web-solutions": "What should your website or application enable users to do?",
  "it-consultancy": "What technology decision or project do you need help with?",
} as const;

export type PublicService = {
  id: string;
  slug: string;
  title: string;
  description: string;
  features: string[];
  form_template: keyof typeof SERVICE_PROMPTS;
  form_version: number;
  delivery_modes: ("remote" | "onsite")[];
};
