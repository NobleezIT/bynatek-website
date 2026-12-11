"use server";
import { revalidatePath } from "next/cache";
import { CustomerOperationError } from "@/lib/customers/rpc";
import { InputValidationError } from "@/lib/customers/validation";
import type { ServiceActionState } from "@/lib/services/types";
import * as S from "@/lib/services/server";
async function execute(operation: (input: unknown) => Promise<string>, input: unknown): Promise<ServiceActionState> {
  try {
    const id = await operation(input);
    revalidatePath("/admin", "layout");
    return { success: "Changes saved.", id };
  } catch (error) {
    if (error instanceof InputValidationError) return { error: error.message, field: error.field };
    if (error instanceof CustomerOperationError) return { error: error.message };
    throw error;
  }
}
export async function createServiceCategoryAction(input: unknown): Promise<ServiceActionState> { return execute(S.createServiceCategory, input); }
export async function updateServiceCategoryAction(input: unknown): Promise<ServiceActionState> { return execute(S.updateServiceCategory, input); }
export async function createServiceCatalogEntryAction(input: unknown): Promise<ServiceActionState> { return execute(S.createServiceCatalogEntry, input); }
export async function updateServiceCatalogEntryAction(input: unknown): Promise<ServiceActionState> { return execute(S.updateServiceCatalogEntry, input); }
export async function setServiceCategoryActiveAction(input: unknown): Promise<ServiceActionState> { return execute(S.setServiceCategoryActive, input); }
export async function setServiceCatalogStatusAction(input: unknown): Promise<ServiceActionState> { return execute(S.setServiceCatalogStatus, input); }
export async function createServiceRequestAction(input: unknown): Promise<ServiceActionState> { return execute(S.createServiceRequest, input); }
export async function reviewServiceRequestAction(input: unknown): Promise<ServiceActionState> { return execute(S.reviewServiceRequest, input); }
export async function linkServiceRequestCustomerAction(input: unknown): Promise<ServiceActionState> { return execute(S.linkServiceRequestCustomer, input); }
export async function registerServiceRequestCustomerAction(input: unknown): Promise<ServiceActionState> { return execute(S.registerServiceRequestCustomer, input); }
export async function addServiceRequestNoteAction(input: unknown): Promise<ServiceActionState> { return execute(S.addServiceRequestNote, input); }
export async function createServiceQuotationAction(input: unknown): Promise<ServiceActionState> { return execute(S.createServiceQuotation, input); }
export async function saveServiceQuotationDraftAction(input: unknown): Promise<ServiceActionState> { return execute(S.saveServiceQuotationDraft, input); }
export async function issueServiceQuotationAction(input: unknown): Promise<ServiceActionState> { return execute(S.issueServiceQuotation, input); }
export async function resolveServiceQuotationAction(input: unknown): Promise<ServiceActionState> { return execute(S.resolveServiceQuotation, input); }
export async function transitionServiceDeliveryAction(input: unknown): Promise<ServiceActionState> { return execute(S.transitionServiceDelivery, input); }
export async function addServiceDeliveryNoteAction(input: unknown): Promise<ServiceActionState> { return execute(S.addServiceDeliveryNote, input); }
export async function recordServicePaymentAction(input: unknown): Promise<ServiceActionState> { return execute(S.recordServicePayment, input); }
export async function verifyServicePaymentAction(input: unknown): Promise<ServiceActionState> { return execute(S.verifyServicePayment, input); }
export async function allocateServicePaymentAction(input: unknown): Promise<ServiceActionState> { return execute(S.allocateServicePayment, input); }
export async function reverseServicePaymentAction(input: unknown): Promise<ServiceActionState> { return execute(S.reverseServicePayment, input); }

export async function prepareAndIssueServiceQuotationAction(input: unknown): Promise<ServiceActionState> {
  return execute(S.prepareAndIssueServiceQuotation, input);
}
export async function confirmAndAllocateServicePaymentAction(input: unknown): Promise<ServiceActionState> {
  return execute(S.confirmAndAllocateServicePayment, input);
}
