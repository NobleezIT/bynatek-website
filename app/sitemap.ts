import type { MetadataRoute } from "next";
import { preIntakeCourses } from "@/lib/academy/pre-intake";

const site = "https://bynatek.com.ng";

export default function sitemap(): MetadataRoute.Sitemap {
  const pages = ["/", "/academy", "/about", "/services", "/it-solutions", "/find-an-expert", "/contact"];
  const courses = Object.keys(preIntakeCourses).map((slug) => `/academy/apply/${slug}`);
  return [...pages, ...courses].map((path) => ({ url: new URL(path, site).href }));
}
