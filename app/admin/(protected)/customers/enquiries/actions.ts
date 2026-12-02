"use server";
import * as S from "@/lib/enquiries/server";
import { CustomerOperationError } from "@/lib/customers/rpc";
import { InputValidationError } from "@/lib/customers/validation";
import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
export type State = {error?:string};
export async function saveEnquiry(_:State, form:FormData):Promise<State> {
 const v=Object.fromEntries(form.entries()); let id:string;
 try { switch(v.operation) {
 case "create": id=await S.createManualEnquiry(v); break;
 case "assign": id=await S.assignEnquiry(v); break;
 case "transfer": id=await S.transferEnquiry(v); break;
 case "link": id=await S.linkEnquiryCustomer(v); break;
 case "status": id=await S.changeEnquiryStatus(v); break;
 case "reopen": id=await S.reopenEnquiry(v); break;
 default:return {error:"Invalid operation."};
 }} catch(e) { if(e instanceof CustomerOperationError || e instanceof InputValidationError) return {error:e.message}; throw e; }
 revalidatePath("/admin/customers/enquiries"); redirect(`/admin/customers/enquiries/${id}`);
}
