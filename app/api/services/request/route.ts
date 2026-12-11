import { serviceWebFormsEnabled } from "@/lib/services/web-forms";
import { createHmac } from "node:crypto";
import { isIP } from "node:net";
import { choice, contact, inputRecord, InputValidationError, text, uuid } from "@/lib/customers/validation";
import { PUBLIC_SERVICE_ACTION, SERVICE_DEPARTMENTS, SERVICE_PROMPTS } from "@/lib/services/public-types";
import { getEnquiryGateway } from "@/lib/supabase/enquiry-gateway";

export const runtime = "nodejs";
const reply = (message: string, status: number) => Response.json({ message }, {
  status, headers: { "Cache-Control": "no-store" },
});

async function readRequest(req: Request) {
  const reader = req.body?.getReader();
  if (!reader) throw new InputValidationError("request", "Request details are missing.");
  const chunks: Uint8Array[] = [];
  let bytes = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    bytes += value.length;
    if (bytes > 16384) {
      await reader.cancel();
      return null;
    }
    chunks.push(value);
  }
  try {
    return inputRecord(JSON.parse(Buffer.concat(chunks).toString("utf8")));
  } catch {
    throw new InputValidationError("request", "Invalid request.");
  }
}

export async function POST(req: Request) {
  if (!serviceWebFormsEnabled()) return reply("Please contact Bynatek on WhatsApp.", 404);
  try {
    const origin = process.env.BYNATEK_PUBLIC_ORIGIN;
    const secret = process.env.TURNSTILE_SECRET_KEY;
    const key = process.env.BYNATEK_RATE_LIMIT_SECRET;
    if (!origin || !secret || !key || key.length < 32) return reply("Online requests are temporarily unavailable.", 503);
    if (req.headers.get("origin") !== origin) return reply("Invalid request origin.", 403);
    if (req.headers.get("content-type")?.split(";")[0].trim().toLowerCase() !== "application/json") {
      return reply("Invalid request format.", 415);
    }

    const host = new URL(origin).hostname;
    const local = process.env.NODE_ENV !== "production" && ["localhost", "127.0.0.1"].includes(host);
    const header = process.env.BYNATEK_TRUSTED_IP_HEADER;
    const ip = local ? "local-development" : header ? req.headers.get(header)?.trim() : null;
    if (!ip || (!local && !isIP(ip))) return reply("Online requests are temporarily unavailable.", 503);
    const digest = (value: string) => createHmac("sha256", key).update(value).digest("hex");
    const sql = getEnquiryGateway();
    const [attempt] = await sql`select public.reserve_enquiry_attempt(${digest("ip:" + ip)}) as allowed`;
    if (!attempt?.allowed) return reply("Too many attempts. Try again later.", 429);

    const form = await readRequest(req);
    if (!form) return reply("Request is too large.", 413);
    if (form.website !== "" || form.privacy_acknowledged !== true) {
      return reply("Please acknowledge the privacy policy and check the request.", 400);
    }

    const id = uuid(form.submission_id, "submission_id");
    const service = uuid(form.service_id, "service_id");
    const department = choice(form.department, "department", SERVICE_DEPARTMENTS);
    const template = choice(form.form_template, "service details", Object.keys(SERVICE_PROMPTS));
    if (form.form_version !== 1) return reply("Reload to use the latest request form.", 409);
    const customerType = choice(form.customer_type, "customer type", ["individual", "organisation"] as const);
    const name = text(form.full_name, "name", 150, true);
    const organisation = customerType === "organisation"
      ? text(form.organisation_name, "organisation", 200, true)
      : text(form.organisation_name, "organisation", 200);
    if (customerType === "individual" && organisation) return reply("Select Organisation to enter an organisation name.", 400);
    const { email, phone } = contact(form);
    const description = text(form.description, "request summary", 5000, true);
    const focus = text(form.focus, "service details", 500, true);
    const mode = choice(form.delivery_mode, "delivery", ["remote", "onsite", "either"] as const);
    const state = mode === "onsite" ? text(form.state, "state", 100, true) : null;
    const city = mode === "onsite" ? text(form.city, "city", 100, true) : null;
    const token = text(form.token, "security check", 2048);
    if (!token) return reply("Complete the security check.", 400);

    const verification = await fetch("https://challenges.cloudflare.com/turnstile/v0/siteverify", {
      method: "POST", body: new URLSearchParams({ secret, response: token }),
      signal: AbortSignal.timeout(10000), cache: "no-store",
    });
    if (!verification.ok) return reply("Security check unavailable. Try again.", 503);
    const result = await verification.json();
    if (result.success !== true || result.hostname !== host || result.action !== PUBLIC_SERVICE_ACTION) {
      return reply("Security check failed. Try again.", 400);
    }

    const [saved] = await sql`select public.submit_public_service_request(
      ${id}::uuid, ${service}::uuid, ${department}, ${template}, ${form.form_version}::integer,
      ${customerType}, ${name}, ${organisation}, ${email}, ${phone}, ${description}, ${focus}, ${mode}, ${state}, ${city},
      ${true}, ${email ? digest("email:" + email) : null}, ${phone ? digest("phone:" + phone) : null}
    ) as result`;
    switch (saved?.result) {
      case "accepted": return reply("Request received. Our team will review it and contact you.", 200);
      case "limited": return reply("Too many requests. Try again later.", 429);
      case "unavailable": return reply("This service or request form changed. Reload and try again.", 409);
      case "conflict": return reply("The earlier submission differs. Reload before sending a new request.", 409);
      default: return reply("Online requests are temporarily unavailable.", 503);
    }
  } catch (error) {
    if (error instanceof InputValidationError) return reply(error.message, 400);
    const code = error instanceof Error && "code" in error ? error.code : undefined;
    if (code === "22023" || code === "23514") return reply("Check the request details and try again.", 400);
    return reply("Unable to submit your request right now. Try again.", 503);
  }
}
