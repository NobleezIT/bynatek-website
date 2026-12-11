import { serviceWebFormsEnabled } from "@/lib/services/web-forms";
import { redirect } from "next/navigation";
import type { Metadata } from "next";
import { PublicServiceRequest } from "@/components/services/PublicServiceRequest";

export const metadata: Metadata = { title: "Request IT Support" };

export default async function Page({ searchParams }: {
  searchParams: Promise<{ service?: string | string[] }>;
}) {
  if (!serviceWebFormsEnabled()) redirect("/it-solutions");
  const { service } = await searchParams;
  return <PublicServiceRequest department="it_solutions" requestedSlug={typeof service === "string" ? service : undefined} />;
}
