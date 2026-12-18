import { createHmac } from "node:crypto";
import { isIP } from "node:net";
import { certificateIdPattern, type VerifiedCertificate } from "@/lib/academy/certificates";
import { getEnquiryGateway } from "@/lib/supabase/enquiry-gateway";

export const runtime = "nodejs";
const response = (body: object, status = 200) => Response.json(body, { status, headers: { "Cache-Control": "no-store" } });

export async function POST(request: Request) {
  try {
    const origin = process.env.BYNATEK_PUBLIC_ORIGIN;
    const secret = process.env.TURNSTILE_SECRET_KEY;
    const key = process.env.BYNATEK_RATE_LIMIT_SECRET;
    if (!origin || !secret || !key || key.length < 32) return response({ message: "Verification temporarily unavailable." }, 503);
    if (request.headers.get("origin") !== origin) return response({ message: "Invalid request." }, 403);
    if (!request.headers.get("content-type")?.startsWith("application/json")) return response({ message: "Invalid request." }, 415);
    const local = process.env.NODE_ENV !== "production" && new URL(origin).hostname === "localhost";
    const trustedHeader = process.env.BYNATEK_TRUSTED_IP_HEADER;
    const ip = local ? "local-development" : trustedHeader ? request.headers.get(trustedHeader)?.trim() : null;
    if (!ip || (!local && !isIP(ip))) return response({ message: "Verification temporarily unavailable." }, 503);

    const reader = request.body?.getReader();
    if (!reader) return response({ message: "Invalid request." }, 400);
    const chunks: Uint8Array[] = [];
    let size = 0;
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      size += value.length;
      if (size > 8192) { await reader.cancel(); return response({ message: "Invalid request." }, 413); }
      chunks.push(value);
    }
    let raw;
    try { raw = JSON.parse(Buffer.concat(chunks).toString("utf8")); }
    catch { return response({ message: "Invalid request." }, 400); }
    if (!raw || typeof raw.certificate_id !== "string" || typeof raw.recipient_name !== "string" || typeof raw.token !== "string") return response({ message: "Enter the certificate ID and recipient name." }, 400);
    const id = raw.certificate_id.trim().toUpperCase();
    const name = raw.recipient_name.trim();
    if (!certificateIdPattern.test(id) || id.length > 80 || !name || name.length > 150 || !raw.token || raw.token.length > 2048) return response({ message: "Enter valid certificate details and complete the security check." }, 400);

    const sql = getEnquiryGateway();
    const digest = createHmac("sha256", key).update("certificate-ip:" + ip).digest("hex");
    const [attempt] = await sql`select public.reserve_enquiry_attempt(${digest}) as allowed`;
    if (!attempt?.allowed) return response({ message: "Too many attempts. Please try again later." }, 429);
    const verification = await fetch("https://challenges.cloudflare.com/turnstile/v0/siteverify", {
      method: "POST", body: new URLSearchParams({ secret, response: raw.token }),
      signal: AbortSignal.timeout(10000), cache: "no-store",
    });
    if (!verification.ok) return response({ message: "Security check unavailable. Try again." }, 503);
    const result = await verification.json();
    if (result.success !== true || result.hostname !== new URL(origin).hostname || result.action !== "certificate_verification") return response({ message: "Security check failed. Please try again." }, 400);
    const [certificate] = await sql<VerifiedCertificate[]>`select * from public.verify_academy_certificate(${id},${name})`;
    return response(certificate ? { certificate } : { message: "No valid issued certificate matches these details. Check the ID and name or contact Bynatek." });
  } catch {
    return response({ message: "Verification temporarily unavailable. Please try again." }, 503);
  }
}
