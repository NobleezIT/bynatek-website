export const resourceCategories = {
  articles: "Articles",
  "tech-news": "Tech news",
  jobs: "Jobs & vacancies",
  scholarships: "Scholarships",
  opportunities: "Other opportunities",
} as const;

export type ResourceCategory = keyof typeof resourceCategories;

export function isResourceCategory(value: string): value is ResourceCategory {
  return Object.hasOwn(resourceCategories, value);
}

import type { BodyImage } from "./body-images";

export type ResourcePost = {
  slug: string;
  title: string;
  summary: string;
  body: string;
  body_images?: Record<string, BodyImage>;
  category: ResourceCategory;
  scope: "nigeria" | "international";
  source_url: string | null;
  deadline: string | null;
  published_at: string | null;
};

export function safeSource(value: string) {
  try {
    const url = new URL(value);
    if (["https:", "http:"].includes(url.protocol) && !url.username && !url.password) return url.href;
  } catch {
    return null;
  }
  return null;
}

export function resourceDate(value: string) {
  return new Intl.DateTimeFormat("en-NG", { dateStyle: "long", timeZone: "Africa/Lagos" }).format(new Date(value));
}
