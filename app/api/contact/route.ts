import { createHmac } from "node:crypto";
import { isIP } from "node:net";
import { validatePublicAcademyApplication, validatePublicEnquiry } from "@/lib/enquiries/validation";
import { InputValidationError } from "@/lib/customers/validation";
import { getEnquiryGateway } from "@/lib/supabase/enquiry-gateway";
export const runtime = "nodejs";
const reply = (message: string, status: number) => Response.json({message}, {status, headers:{"Cache-Control":"no-store"}});
export async function POST(req: Request) {
 try {
  const origin = process.env.BYNATEK_PUBLIC_ORIGIN;
  const secret = process.env.TURNSTILE_SECRET_KEY;
  const key = process.env.BYNATEK_RATE_LIMIT_SECRET;
  if (!origin || !secret || !key || key.length < 32) return reply("Contact form temporarily unavailable.",503);
  if (req.headers.get("origin") !== origin) return reply("Invalid request.",403);
  if (!req.headers.get("content-type")?.startsWith("application/json")) return reply("Invalid request.",415);
  const local = process.env.NODE_ENV !== "production" && new URL(origin).hostname === "localhost";
  // Production requires a verified, non-spoofable ingress header; never trust arbitrary forwarded headers.
  const header = process.env.BYNATEK_TRUSTED_IP_HEADER;
  const ip = local ? "local-development" : header ? req.headers.get(header)?.trim() : null;
  if (!ip || (!local && !isIP(ip))) return reply("Contact form temporarily unavailable.",503);
  const digest = (v:string) => createHmac("sha256",key).update(v).digest("hex");
  const sql = getEnquiryGateway();
  const [attempt] = await sql`select public.reserve_enquiry_attempt(${digest("ip:"+ip)}) as allowed`;
  if (!attempt?.allowed) return reply("Too many attempts. Please try again later.",429);
  const reader = req.body?.getReader();
  if (!reader) return reply("Invalid request.",400);
  const chunks: Uint8Array[] = []; let size=0;
  while(true){const {done,value}=await reader.read(); if(done) break; size+=value.length; if(size>16384){await reader.cancel();return reply("Message too large.",413);} chunks.push(value);}
  let raw; try {raw=JSON.parse(Buffer.concat(chunks).toString("utf8"));} catch {return reply("Invalid request.",400);}
  const application = raw?.kind === "academy_application";
  const data = application ? validatePublicAcademyApplication(raw) : validatePublicEnquiry(raw);
  if(raw.website !== "") return reply("Unable to submit enquiry.",400);
  if(typeof raw.token !== "string" || !raw.token || raw.token.length>2048) return reply("Complete the security check.",400);
  const verification=await fetch("https://challenges.cloudflare.com/turnstile/v0/siteverify",{method:"POST",body:new URLSearchParams({secret,response:raw.token}),signal:AbortSignal.timeout(10000),cache:"no-store"});
  if(!verification.ok) return reply("Security check unavailable. Try again.",503);
  const result=await verification.json();
  if(result.success!==true || result.hostname!==new URL(origin).hostname || result.action!=="contact_enquiry") return reply("Security check failed. Please try again.",400);
  const [saved]=await sql`select public.submit_rate_limited_enquiry(${data.submission_id}::uuid,${data.full_name},${data.category},${data.subject},${data.message},${"development-2026-12-01"},${true},${data.email},${data.phone},${data.email?digest("email:"+data.email):null},${data.phone?digest("phone:"+data.phone):null}) as accepted`;
  return saved?.accepted ? reply(application ? "Application received. We’ll contact you on WhatsApp to confirm dates. No payment is due now." : "Thank you. Your enquiry has been received.",200) : reply("Too many enquiries. Please try again later.",429);
 } catch(error) {
  if(error instanceof InputValidationError) return reply(error.message,400);
  return reply("Unable to submit your enquiry right now. Please try again.",503);
 }
}
