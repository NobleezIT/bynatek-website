import { ArrowRight } from "lucide-react";
import { contactLinks } from "@/lib/company";

export function WhatsAppLink({ message, label, className }: {
  message: string;
  label: string;
  className: string;
}) {
  return (
    <a href={`${contactLinks.whatsapp}?${new URLSearchParams({ text: message })}`} className={`press-feedback ${className}`}>
      {label}
      <ArrowRight size={18} aria-hidden="true" />
    </a>
  );
}
