import { serviceWebFormsEnabled } from "@/lib/services/web-forms";
import { WhatsAppLink } from "@/components/services/WhatsAppLink";
import type { Metadata } from "next";
import PageHeader from "@/components/ui/PageHeader";
import { PaymentProofUpload } from "@/components/services/PaymentProofUpload";

export const metadata: Metadata = {
  title: "Upload payment proof",
  robots: { index: false, follow: false },
  referrer: "no-referrer",
};

export default function Page() {
  if (!serviceWebFormsEnabled()) {
    return (
      <main>
        <PageHeader title="Confirm a bank transfer" description="Let us know on WhatsApp when you’ve made a transfer. We’ll check our bank account and confirm your payment.">
          <WhatsAppLink
            message="Hi Bynatek, I’ve made a bank transfer and would like to confirm it."
            label="Message us on WhatsApp"
            className="mt-7 inline-flex items-center gap-2 rounded-lg bg-white px-6 py-3 font-semibold text-primary hover:bg-slate-100"
          />
        </PageHeader>
      </main>
    );
  }
  return (
    <main>
      <PageHeader title="Upload payment proof" description="Send your receipt using the private link for your quotation. Staff will verify the payment before confirming it." />
      <section className="mx-auto max-w-2xl px-6 py-10"><PaymentProofUpload /></section>
    </main>
  );
}
