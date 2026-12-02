"use server";
import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import * as S from "@/lib/customers/server";
import { CustomerOperationError } from "@/lib/customers/rpc";
import { InputValidationError } from "@/lib/customers/validation";
import type { DuplicateReview } from "@/lib/customers/types";
import { requireRole } from "@/lib/auth/server";
export type FormState = { error?: string; review?: DuplicateReview; values?: Record<string,string>; success?: string };
function failure(e: unknown): FormState { if(e instanceof CustomerOperationError || e instanceof InputValidationError) return {error:e.message}; throw e; }
export async function saveCustomer(_: FormState, form: FormData): Promise<FormState> {
  await requireRole("super_admin");
  const v = Object.fromEntries([...form.entries()].filter((entry): entry is [string,string] => typeof entry[1] === "string"));
  let id: string;
  try {
    if(v.intent === "review") return {values:v,review:await S.getCustomerDuplicateReview({...v,exclude_customer_id:v.customer_id || null})};
    if(v.intent !== "save" || !v.duplicate_review_token) return {error:"Review the customer details first."};
    id = v.customer_id ? await S.updateCustomer(v) : await S.createCustomer(v);
  } catch(e) { return {...failure(e),values:v}; }
  revalidatePath("/admin"); revalidatePath("/admin/customers"); redirect(`/admin/customers/${id}`);
}
export async function manageCustomer(_: FormState, form: FormData): Promise<FormState> {
  await requireRole("super_admin");
  const v = Object.fromEntries(form.entries());
  try {
    switch(v.operation) {
      case "assign": await S.assignCustomerDepartment(v); break;
      case "deactivate": await S.deactivateCustomerDepartment(v); break;
      case "status": await S.changeCustomerStatus(v); break;
      case "archive": await S.archiveCustomer(v); break;
      case "restore": await S.restoreCustomer(v); break;
      case "merge": await S.mergeCustomers({...v,transfer_departments:form.getAll("transfer_departments")}); break;
      default: return {error:"Invalid operation."};
    }
  } catch(e) { return failure(e); }
  revalidatePath("/admin"); revalidatePath("/admin/customers");
  if(v.operation === "merge") redirect(`/admin/customers/${v.primary_customer_id}`);
  return {success:"Changes saved."};
}
