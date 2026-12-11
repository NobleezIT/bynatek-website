"use server";

import { serviceWebFormsEnabled } from "@/lib/services/web-forms";
import { createHash, randomBytes } from "node:crypto";
import { callRpc, CustomerOperationError } from "@/lib/customers/rpc";
import { choice, InputValidationError, uuid } from "@/lib/customers/validation";
import { SERVICE_DEPARTMENTS } from "@/lib/services/public-types";

type ProofLinkState = { error?: string; url?: string };

export async function issueServiceProofLink(_: ProofLinkState, form: FormData): Promise<ProofLinkState> {
  if (!serviceWebFormsEnabled()) return { error: "Payment proof uploads are paused." };
  try {
    const origin = process.env.BYNATEK_PUBLIC_ORIGIN;
    if (!origin) return { error: "Payment proof links are temporarily unavailable." };
    const url = new URL("/payment-proof", origin);
    if (url.protocol !== "https:" && !(
      process.env.NODE_ENV !== "production" && ["localhost", "127.0.0.1"].includes(url.hostname)
    )) return { error: "Payment proof links are temporarily unavailable." };

    const token = randomBytes(32).toString("base64url");
    await callRpc<string>("services.payments.record", "issue_service_payment_proof_link", {
      p_department: choice(form.get("department"), "department", SERVICE_DEPARTMENTS),
      p_quotation_id: uuid(form.get("quotation_id"), "quotation"),
      p_token_hash: createHash("sha256").update(token).digest("hex"),
    });
    url.hash = token;
    return { url: url.href };
  } catch (error) {
    if (error instanceof CustomerOperationError || error instanceof InputValidationError) return { error: error.message };
    return { error: "Unable to create the payment proof link." };
  }
}
