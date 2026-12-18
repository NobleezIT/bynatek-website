import type { MetadataRoute } from "next";
import { preIntakeCourses } from "@/lib/academy/pre-intake";

import { publicResources } from "@/lib/resources/public";

const site = "https://bynatek.com.ng";

export default async function sitemap(): Promise<MetadataRoute.Sitemap> {
  const pages = ["/", "/academy", "/academy/verify-certificate", "/about", "/services", "/it-solutions", "/find-an-expert", "/contact", "/resources"];
  const courses = Object.keys(preIntakeCourses).map((slug) => `/academy/apply/${slug}`);
  const { data, error } = await (await publicResources()).select("slug");
  if (error) console.error("Could not list resource URLs", error.code);
  const resources = (data ?? []).map(({ slug }) => "/resources/" + slug);
  return [...pages, ...courses, ...resources].map((path) => ({ url: new URL(path, site).href }));
}
