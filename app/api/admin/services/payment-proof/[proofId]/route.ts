import { callRpc, CustomerOperationError } from "@/lib/customers/rpc";
import { choice, InputValidationError, uuid } from "@/lib/customers/validation";
import { SERVICE_DEPARTMENTS } from "@/lib/services/public-types";

export const runtime = "nodejs";

export async function GET(req: Request, { params }: { params: Promise<{ proofId: string }> }) {
  try {
    const department = choice(new URL(req.url).searchParams.get("department"), "department", SERVICE_DEPARTMENTS);
    const proofId = uuid((await params).proofId, "proof");
    const proof = await callRpc<{ media_type: string; content: string }>("services.finance.view", "download_service_payment_proof", {
      p_department: department, p_proof_id: proofId,
    });
    if (!["image/png", "image/jpeg"].includes(proof.media_type)) return new Response(null, { status: 404 });
    const extension = proof.media_type === "image/png" ? "png" : "jpg";
    return new Response(Uint8Array.from(Buffer.from(proof.content, "base64")), {
      headers: {
        "Content-Type": proof.media_type,
        "Content-Disposition": `attachment; filename="payment-proof-${proofId}.${extension}"`,
        "Cache-Control": "private, no-store",
        "X-Content-Type-Options": "nosniff",
        "Cross-Origin-Resource-Policy": "same-origin",
      },
    });
  } catch (error) {
    if (error instanceof CustomerOperationError || error instanceof InputValidationError) {
      return new Response(null, { status: 404, headers: { "Cache-Control": "no-store" } });
    }
    throw error;
  }
}
