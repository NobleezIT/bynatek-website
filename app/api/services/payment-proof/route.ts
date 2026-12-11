import { serviceWebFormsEnabled } from "@/lib/services/web-forms";
import { createHash, createHmac } from "node:crypto";
import { isIP } from "node:net";
import { getEnquiryGateway } from "@/lib/supabase/enquiry-gateway";

export const runtime = "nodejs";
const maxBytes = 1048576;
const reply = (message: string, status: number) => Response.json({ message }, {
  status, headers: { "Cache-Control": "no-store" },
});

export async function POST(req: Request) {
  if (!serviceWebFormsEnabled()) return reply("Please contact Bynatek on WhatsApp.", 404);
  try {
    const origin = process.env.BYNATEK_PUBLIC_ORIGIN;
    const key = process.env.BYNATEK_RATE_LIMIT_SECRET;
    if (!origin || !key || key.length < 32) return reply("Uploads are temporarily unavailable.", 503);
    if (req.headers.get("origin") !== origin) return reply("Invalid request origin.", 403);

    const token = req.headers.get("x-bynatek-proof-token");
    if (!token || !/^[A-Za-z0-9_-]{43}$/.test(token)) return reply("This upload link is unavailable.", 404);
    const mime = req.headers.get("content-type");
    if (mime !== "image/png" && mime !== "image/jpeg") return reply("Choose a PNG or JPEG image.", 415);
    if (Number(req.headers.get("content-length")) > maxBytes) return reply("Choose an image no larger than 1 MB.", 413);

    const host = new URL(origin).hostname;
    const local = process.env.NODE_ENV !== "production" && (host === "localhost" || host === "127.0.0.1");
    const header = process.env.BYNATEK_TRUSTED_IP_HEADER;
    const ip = local ? "local-development" : header ? req.headers.get(header)?.trim() : null;
    if (!ip || (!local && !isIP(ip))) return reply("Uploads are temporarily unavailable.", 503);
    const gateway = getEnquiryGateway();
    const ipHash = createHmac("sha256", key).update("proof-ip:" + ip).digest("hex");
    const [attempt] = await gateway`select public.reserve_enquiry_attempt(${ipHash}) as allowed`;
    if (!attempt?.allowed) return reply("Too many attempts. Try again later.", 429);

    const reader = req.body?.getReader();
    if (!reader) return reply("Choose a PNG or JPEG image.", 400);
    const chunks: Uint8Array[] = [];
    let length = 0;
    for (;;) {
      const { done, value } = await reader.read();
      if (done) break;
      length += value.length;
      if (length > maxBytes) {
        await reader.cancel();
        return reply("Choose an image no larger than 1 MB.", 413);
      }
      chunks.push(value);
    }
    const image = Buffer.concat(chunks);
    const valid = mime === "image/png"
      ? image.subarray(0, 8).equals(Buffer.from("89504e470d0a1a0a", "hex"))
      : image.length >= 8 && image.subarray(0, 3).equals(Buffer.from("ffd8ff", "hex"));
    if (!valid) return reply("Choose a valid PNG or JPEG image.", 400);

    const digest = createHash("sha256").update(token).digest("hex");
    const [saved] = await gateway`select public.submit_service_payment_proof(
      ${digest}, ${mime}, decode(${image.toString("base64")}, 'base64')
    ) as result`;
    if (saved?.result === "accepted") return reply("Proof received. Staff will verify the payment manually.", 200);
    if (saved?.result === "used") return reply("This link already received a proof image. Ask for a new link to send another.", 409);
    return reply("This upload link is unavailable. Ask for a new link.", 404);
  } catch {
    return reply("Unable to upload your proof right now. Try again.", 503);
  }
}
