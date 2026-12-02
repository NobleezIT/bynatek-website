"use server";
import { requirePermission, requireRole } from "@/lib/auth/server";
import * as R from "@/lib/customers/registrations";
import { getCustomerDuplicateReview } from "@/lib/customers/server";
import { CustomerOperationError } from "@/lib/customers/rpc";
import { InputValidationError } from "@/lib/customers/validation";
import { revalidatePath } from "next/cache";
import type { DuplicateReview } from "@/lib/customers/types";
export type State={error?:string;success?:string;review?:DuplicateReview};
export async function registrationAction(_:State,form:FormData):Promise<State>{
 await requirePermission("customers.create"); const v=Object.fromEntries(form.entries());
 try { if ((v.intent === "approve" || v.intent === "reject") && (typeof v.review_notes !== "string" || !v.review_notes.trim())) return {error:"Review notes are required for approval or rejection."}; switch(v.intent){
 case "submit": await R.submitCustomerRegistration(v); break;
 case "cancel": await R.cancelRegistration(v); break;
 case "start": await requireRole("super_admin"); await R.startRegistrationReview(v); break;
 case "reject": await requireRole("super_admin"); await R.rejectRegistration(v); break;
 case "review": {await requireRole("super_admin"); const [r]=await R.listRegistrationRequests({request_id:v.request_id}); if(!r||r.status!=="under_review")return {error:"Request unavailable for review."}; return {review:await getCustomerDuplicateReview(r)};}
 case "approve": await requireRole("super_admin"); await R.approveRegistration(v); break;
 default:return {error:"Invalid operation."}; }
 }catch(e){if(e instanceof CustomerOperationError||e instanceof InputValidationError)return {error:e.message};throw e;}
 revalidatePath("/admin");revalidatePath("/admin/customers");revalidatePath("/admin/customers/registrations");return {success:"Operation completed."};
}
