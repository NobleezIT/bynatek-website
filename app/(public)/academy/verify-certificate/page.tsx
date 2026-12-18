import type { Metadata } from "next";
import Link from "next/link";
import PageHeader from "@/components/ui/PageHeader";
import CertificateVerificationForm from "@/components/academy/CertificateVerificationForm";

export const metadata: Metadata = {
  title: "Verify a certificate",
  description: "Verify a certificate issued by Bynatek Digital Limited using its certificate ID and recipient name.",
};

export default function VerifyCertificate() {
  return <main>
    <PageHeader title="Verify a certificate" description="Confirm an Academy certificate issued by Bynatek Digital Limited." />
    <section className="mx-auto max-w-xl px-6 py-14">
      <p className="mb-6 text-muted">Enter the certificate ID and recipient name as they appear on the certificate.</p>
      <CertificateVerificationForm />
      <Link href="/contact" className="mt-6 inline-block font-semibold text-primary underline">Contact Bynatek for assistance</Link>
    </section>
  </main>;
}
