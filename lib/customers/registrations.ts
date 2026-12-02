import "server-only";
import { callRpc, rpcArgs } from "./rpc";
import * as V from "./validation";
import type * as T from "./types";
export async function listRegistrationRequests(input: unknown = {}) { return callRpc<T.RegistrationRequest[]>("customers.create","list_customer_registration_requests",rpcArgs(V.validateRegistrationFilters(input))); }
export async function submitCustomerRegistration(input: unknown) { return callRpc<string>("customers.create","submit_customer_registration",rpcArgs(V.validateRegistrationInput(input))); }
export async function startRegistrationReview(input: unknown) {
  const v = V.inputRecord(input);
  return callRpc<string>("customers.update", "start_customer_registration_review", rpcArgs({request_id: V.uuid(v.request_id,"request_id"), expected_updated_at: V.timestamp(v.expected_updated_at)}), true);
}
export async function approveRegistration(input: unknown) {
  const v = V.inputRecord(input);
  return callRpc<string>("customers.update", "approve_customer_registration", rpcArgs({request_id: V.uuid(v.request_id,"request_id"), expected_updated_at: V.timestamp(v.expected_updated_at), existing_customer_id: V.optionalUuid(v.existing_customer_id,"existing_customer_id"), review_notes: V.text(v.review_notes,"review_notes",2000), ...V.validateDuplicateConfirmation(v)}), true);
}
export async function rejectRegistration(input: unknown) {
  const v = V.inputRecord(input);
  return callRpc<string>("customers.update", "reject_customer_registration", rpcArgs({request_id: V.uuid(v.request_id,"request_id"), expected_updated_at: V.timestamp(v.expected_updated_at), review_notes: V.text(v.review_notes,"review_notes",2000,true)}), true);
}
export async function cancelRegistration(input: unknown) {
  const v = V.inputRecord(input);
  return callRpc<string>("customers.create", "cancel_customer_registration", rpcArgs({request_id: V.uuid(v.request_id,"request_id"), expected_updated_at: V.timestamp(v.expected_updated_at)}), false);
}
