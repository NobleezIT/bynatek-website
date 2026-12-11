import { serviceWebFormsEnabled } from "@/lib/services/web-forms";
import { redirect } from "next/navigation";
import type { Metadata } from "next";
import { PublicServiceRequest } from "@/components/services/PublicServiceRequest";

export const metadata: Metadata = { title: "Request a Professional Service" };

export default async function Page({ searchParams }: {
  searchParams: Promise<{ service?: string | string[] }>;
}) {
  if (!serviceWebFormsEnabled()) redirect("/services");
  const { service } = await searchParams;
  return <PublicServiceRequest department="professional_services" requestedSlug={typeof service === "string" ? service : undefined} />;
}
