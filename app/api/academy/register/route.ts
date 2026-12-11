import { createHmac } from "node:crypto";
import { isIP } from "node:net";
import { isPublicAcademyCohortApproved } from "@/lib/academy/public-cohorts";
import { validatePublicRegistration } from "@/lib/academy/public-registration-validation";
import { InputValidationError } from "@/lib/customers/validation";
import { getEnquiryGateway } from "@/lib/supabase/enquiry-gateway";
export const runtime = "nodejs";
const reply = (message: string, status: number) => Response.json({message}, {status, headers:{"Cache-Control":"no-store"}});
export async function POST(req: Request) {
 try {
  const origin = process.env.BYNATEK_PUBLIC_ORIGIN;
  const secret = process.env.TURNSTILE_SECRET_KEY;
  const key = process.env.BYNATEK_RATE_LIMIT_SECRET;
  if (!origin || !secret || !key || key.length < 32) return reply("Registration form temporarily unavailable.",503);
  if (req.headers.get("origin") !== origin) return reply("Invalid request.",403);
  if (!req.headers.get("content-type")?.startsWith("application/json")) return reply("Invalid request.",415);
  const local = process.env.NODE_ENV !== "production" && new URL(origin).hostname === "localhost";
  // Production requires a verified, non-spoofable ingress header; never trust arbitrary forwarded headers.
  const header = process.env.BYNATEK_TRUSTED_IP_HEADER;
  const ip = local ? "local-development" : header ? req.headers.get(header)?.trim() : null;
  if (!ip || (!local && !isIP(ip))) return reply("Registration form temporarily unavailable.",503);
  const digest = (v:string) => createHmac("sha256",key).update(v).digest("hex");
  const sql = getEnquiryGateway();
  const [attempt] = await sql`select public.reserve_enquiry_attempt(${digest("ip:"+ip)}) as allowed`;
  if (!attempt?.allowed) return reply("Too many attempts. Please try again later.",429);
  const reader = req.body?.getReader();
  if (!reader) return reply("Invalid request.",400);
  const chunks: Uint8Array[] = []; let size=0;
  while(true){const {done,value}=await reader.read(); if(done) break; size+=value.length; if(size>16384){await reader.cancel();return reply("Message too large.",413);} chunks.push(value);}
  let raw; try {raw=JSON.parse(Buffer.concat(chunks).toString("utf8"));} catch {return reply("Invalid request.",400);}
  const data=validatePublicRegistration(raw);
  if(raw.website !== "") return reply("Unable to submit registration.",400);
  if (!isPublicAcademyCohortApproved(data.cohort_id)) return reply("This cohort is no longer available for registration.", 409);
  if(typeof raw.token !== "string" || !raw.token || raw.token.length>2048) return reply("Complete the security check.",400);
  const verification=await fetch("https://challenges.cloudflare.com/turnstile/v0/siteverify",{method:"POST",body:new URLSearchParams({secret,response:raw.token}),signal:AbortSignal.timeout(10000),cache:"no-store"});
  if(!verification.ok) return reply("Security check unavailable. Try again.",503);
  const result=await verification.json();
  if(result.success!==true || result.hostname!==new URL(origin).hostname || result.action!=="academy_registration") return reply("Security check failed. Please try again.",400);
  const [saved]=await sql`select public.submit_public_academy_registration(${data.submission_id}::uuid,${data.cohort_id}::uuid,${data.type},${data.name},${data.email},${data.phone},${data.participant},${data.age},${data.relationship},${true},${data.consent},${data.email?digest("email:"+data.email):null},${data.phone?digest("phone:"+data.phone):null}) as result`;
  switch(saved?.result){
   case "accepted": return reply("Registration received. Our team will review your application. No seat or payment is confirmed.",200);
   case "limited": return reply("Too many submissions. Please try again later.",429);
   case "unavailable": return reply("This cohort is no longer available for registration.",409);
   case "conflict": return reply("Submission changed. Reload the page before submitting again.",409);
   default: return reply("Registration temporarily unavailable.",503);
  }
 } catch(error) {
  if(error instanceof InputValidationError) return reply(error.message,400);
  return reply("Unable to submit your registration right now. Please try again.",503);
 }
}
