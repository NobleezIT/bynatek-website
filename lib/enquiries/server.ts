import "server-only";
import { callRpc, rpcArgs } from "../customers/rpc";
import * as V from "../customers/validation";
import { CUSTOMER_DEPARTMENTS } from "../customers/constants";
import { ENQUIRY_STATUSES } from "./constants";
import { validateManualEnquiry, validateEnquiryFilters } from "./validation";
import type * as T from "./types";
export async function listEnquiries(input: unknown = {}) { return callRpc<T.Enquiry[]>("enquiries.view","list_contact_enquiries",rpcArgs(validateEnquiryFilters(input))); }
export async function getEnquiryDetails(id: unknown) { return callRpc<T.EnquiryDetails>("enquiries.view","get_contact_enquiry_details",{p_enquiry_id:V.uuid(id,"enquiry_id")}); }
export async function createManualEnquiry(input: unknown) { return callRpc<string>("enquiries.create","create_manual_enquiry",rpcArgs(validateManualEnquiry(input))); }
export async function assignEnquiry(input: unknown) {
  const v = V.inputRecord(input);
  return callRpc<string>("enquiries.assign", "assign_contact_enquiry", rpcArgs({enquiry_id: V.uuid(v.enquiry_id,"enquiry_id"), expected_updated_at: V.timestamp(v.expected_updated_at), staff_id: V.uuid(v.staff_id,"staff_id")}), true);
}
export async function transferEnquiry(input: unknown) {
  const v = V.inputRecord(input);
  return callRpc<string>("enquiries.assign", "transfer_contact_enquiry", rpcArgs({enquiry_id: V.uuid(v.enquiry_id,"enquiry_id"), expected_updated_at: V.timestamp(v.expected_updated_at), department: V.optionalChoice(v.department,"department",CUSTOMER_DEPARTMENTS)}), true);
}
export async function linkEnquiryCustomer(input: unknown) {
  const v = V.inputRecord(input);
  return callRpc<string>("enquiries.assign", "link_contact_enquiry_customer", rpcArgs({enquiry_id: V.uuid(v.enquiry_id,"enquiry_id"), expected_updated_at: V.timestamp(v.expected_updated_at), customer_id: V.uuid(v.customer_id,"customer_id")}), true);
}
export async function changeEnquiryStatus(input: unknown) {
  const v = V.inputRecord(input);
  return callRpc<string>("enquiries.manage", "change_contact_enquiry_status", rpcArgs({enquiry_id: V.uuid(v.enquiry_id,"enquiry_id"), expected_updated_at: V.timestamp(v.expected_updated_at), status: V.choice(v.status,"status",ENQUIRY_STATUSES), resolution_summary: V.text(v.resolution_summary,"resolution_summary",2000)}), false);
}
export async function reopenEnquiry(input: unknown) {
  const v = V.inputRecord(input);
  return callRpc<string>("enquiries.assign", "reopen_contact_enquiry", rpcArgs({enquiry_id: V.uuid(v.enquiry_id,"enquiry_id"), expected_updated_at: V.timestamp(v.expected_updated_at)}), true);
}
