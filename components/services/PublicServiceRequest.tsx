import Link from "next/link";
import PageHeader from "@/components/ui/PageHeader";
import { listPublicServices } from "@/lib/services/public";
import type { PublicServiceDepartment } from "@/lib/services/public-types";
import { PublicServiceRequestForm } from "./PublicServiceRequestForm";

export async function PublicServiceRequest({ department, requestedSlug }: {
  department: PublicServiceDepartment;
  requestedSlug?: string;
}) {
  const title = department === "it_solutions" ? "Request IT Support" : "Request a Professional Service";
  const cataloguePath = department === "it_solutions" ? "/it-solutions" : "/services";
  const services = await listPublicServices(department).catch(() => null);
  const selected = services?.find(service => service.slug === requestedSlug);

  return (
    <main>
      <PageHeader title={title} description="Tell us what you need so our team can review your request and discuss a quotation." />
      <section className="mx-auto max-w-3xl space-y-4 px-6 py-10">
        <Link href={cataloguePath} className="text-secondary underline">Back to services</Link>
        {services?.length ? (
          <>
            {requestedSlug && !selected && <p role="status">That service is unavailable. Choose another service below.</p>}
            <PublicServiceRequestForm department={department} services={services} initialSlug={selected?.slug} />
          </>
        ) : (
          <p>{services ? "There are no services accepting online requests right now." : "The service catalogue is temporarily unavailable."} <Link href="/contact" className="text-secondary underline">Contact us</Link> for assistance.</p>
        )}
      </section>
    </main>
  );
}
