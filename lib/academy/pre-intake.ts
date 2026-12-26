export const preIntakeCourses = {
  "computer-essentials": {
    title: "Computer Essentials: Microsoft Office and Google Workspace",
    formats: ["In-person group", "In-person one-to-one"],
  },
  "data-analysis-excel-power-bi-sql": {
    title: "Data Analysis with Excel, Power BI and SQL",
    formats: ["In-person group", "Online group", "In-person one-to-one"],
  },
  "data-analysis-excel-python": {
    title: "Data Analysis with Excel and Python",
    formats: ["In-person group", "Online group", "In-person one-to-one"],
  },
  "data-science-python": {
    title: "Data Science with Python",
    formats: ["In-person group", "Online group", "In-person one-to-one"],
  },
  "programming-fundamentals-python": {
    title: "Programming Fundamentals with Python",
    formats: ["In-person", "Online"],
  },
  "cybersecurity-ethical-hacking": {
    title: "Cybersecurity Fundamentals & Ethical Hacking",
    formats: ["In-person / Hybrid", "Online"],
  },
  "front-end-web-development": {
    title: "Front-End Web Development",
    formats: ["In-person", "Online"],
  },
  "ui-ux-product-design": {
    title: "UI/UX & Product Design",
    formats: ["In-person", "Online"],
  },
} as const;

export function getPreIntakeCourse(slug: unknown) {
  if (typeof slug !== "string" || !Object.hasOwn(preIntakeCourses, slug)) return null;
  return { slug, ...preIntakeCourses[slug as keyof typeof preIntakeCourses] };
}

export type PreIntakeCourse = NonNullable<ReturnType<typeof getPreIntakeCourse>>;