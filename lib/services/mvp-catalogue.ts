type CatalogueEntry = {
  slug: string;
  title: string;
  description: string;
  features: readonly string[];
};

export const professionalServicesCatalogue = [
  {
    slug: "data-analytics",
    title: "Data Analytics & Business Intelligence",
    description: "Make sense of your data and turn it into reports and dashboards you can use.",
    features: ["Data cleaning and analysis", "Dashboards and reporting", "Excel, Power BI, SQL and Python"],
  },
  {
    slug: "research-support",
    title: "Research Data Support",
    description: "Get technical guidance with preparing, analysing and interpreting your research data.",
    features: ["Data preparation and validation", "Statistical analysis", "Interpretation and visualisation"],
  },
  {
    slug: "student-project-thesis-support",
    title: "Student Project & Thesis Support",
    description: "Get guidance with your final-year project, dissertation or thesis, from planning your research to explaining your findings.",
    features: [
      "Research questions, study design and proposal guidance",
      "Data preparation and analysis with SPSS, SmartPLS, Excel or Python",
      "Results interpretation, presentation and feedback on your own draft",
    ],
  },
  {
    slug: "business-registration",
    title: "CAC & Business Registration Assistance",
    description: "Get help preparing the paperwork and understanding the steps to register a business in Nigeria.",
    features: ["Business name and company registration guidance", "Document preparation", "Help navigating the registration process"],
  },
  {
    slug: "business-consultancy",
    title: "Business & Digital Consultancy",
    description: "Improve day-to-day operations with practical changes to your tools and workflows.",
    features: ["Business process review", "Digital workflow improvements", "Technology adoption guidance"],
  },
] as const satisfies readonly CatalogueEntry[];

export const itSolutionsCatalogue = [
  {
    slug: "computer-support",
    title: "Computer & Software Support",
    description: "Get help troubleshooting computers, setting up software and improving system performance.",
    features: ["Computer and software troubleshooting", "Operating system setup and updates", "Backup and recovery assistance"],
  },
  {
    slug: "networking",
    title: "Networking & Connectivity",
    description: "Set up or troubleshoot Wi-Fi and local networks for your home or small business.",
    features: ["Wi-Fi and network setup", "Internet connectivity troubleshooting", "Network security configuration"],
  },
  {
    slug: "web-solutions",
    title: "Website & Digital Solutions",
    description: "Build or improve your business website and the tools you use to work online.",
    features: ["Business website development", "Website maintenance", "Domain and hosting assistance"],
  },
  {
    slug: "it-consultancy",
    title: "IT Consultancy",
    description: "Get help choosing technology and planning how to put it to work.",
    features: ["Technology needs assessment", "Hardware and software recommendations", "IT planning and implementation guidance"],
  },
] as const satisfies readonly CatalogueEntry[];
