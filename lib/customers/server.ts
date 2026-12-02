import "server-only";
import { callRpc, rpcArgs } from "./rpc";
import * as V from "./validation";
import * as C from "./constants";
import type * as T from "./types";
export async function listCustomers(input: unknown = {}) { return callRpc<T.Customer[]>("customers.view", "list_customers", rpcArgs(V.validateCustomerFilters(input))); }
export async function getCustomerDetails(id: unknown) { return callRpc<T.CustomerDetails>("customers.view", "get_customer_details", {p_customer_id: V.uuid(id,"customer_id")}); }
export async function countCustomers() { return callRpc<number>("customers.view", "count_customers"); }
export async function findCustomerDuplicates(input: unknown) {
  const v = V.inputRecord(input); const {customer_type: _customerType, ...identity} = V.validateCustomerIdentity(v);
  return callRpc<T.DuplicateCandidate[]>("customers.create", "find_customer_duplicates", rpcArgs({...identity, exclude_customer_id: V.optionalUuid(v.exclude_customer_id,"exclude_customer_id")}));
}
export async function getCustomerDuplicateReview(input: unknown) {
  const v = V.inputRecord(input);
  return callRpc<T.DuplicateReview>("customers.create", "get_customer_duplicate_review", rpcArgs({...V.validateCustomerIdentity(v), exclude_customer_id: V.optionalUuid(v.exclude_customer_id,"exclude_customer_id")}), true);
}
export async function createCustomer(input: unknown) {
  return callRpc<string>("customers.create", "create_customer", rpcArgs({...V.validateCustomerInput(input), ...V.validateDuplicateConfirmation(input)}), true);
}
export async function updateCustomer(input: unknown) {
  const v = V.inputRecord(input);
  return callRpc<string>("customers.update", "update_customer", rpcArgs({...V.validateCustomerIdentity(v), ...V.validateDuplicateConfirmation(v), customer_id: V.uuid(v.customer_id,"customer_id"), expected_updated_at: V.timestamp(v.expected_updated_at)}), true);
}
export async function assignCustomerDepartment(input: unknown) {
  const v = V.inputRecord(input);
  return callRpc<string>("customers.departments.manage", "assign_customer_department", rpcArgs({customer_id: V.uuid(v.customer_id,"customer_id"), department: V.choice(v.department,"department",C.CUSTOMER_DEPARTMENTS)}), true);
}
export async function deactivateCustomerDepartment(input: unknown) {
  const v = V.inputRecord(input);
  return callRpc<string>("customers.departments.manage", "deactivate_customer_department", rpcArgs({customer_id: V.uuid(v.customer_id,"customer_id"), department: V.choice(v.department,"department",C.CUSTOMER_DEPARTMENTS)}), true);
}
export async function changeCustomerStatus(input: unknown) {
  const v = V.inputRecord(input);
  return callRpc<string>("customers.update", "change_customer_status", rpcArgs({customer_id: V.uuid(v.customer_id,"customer_id"), expected_updated_at: V.timestamp(v.expected_updated_at), status: V.choice(v.status,"status",["active","inactive"] as const)}), true);
}
export async function archiveCustomer(input: unknown) {
  const v = V.inputRecord(input);
  return callRpc<string>("customers.archive", "archive_customer", rpcArgs({customer_id: V.uuid(v.customer_id,"customer_id"), expected_updated_at: V.timestamp(v.expected_updated_at), reason: V.choice(v.reason,"reason",C.ARCHIVE_REASONS)}), true);
}
export async function restoreCustomer(input: unknown) {
  const v = V.inputRecord(input);
  return callRpc<string>("customers.archive", "restore_customer", rpcArgs({customer_id: V.uuid(v.customer_id,"customer_id"), expected_updated_at: V.timestamp(v.expected_updated_at)}), true);
}
export async function mergeCustomers(input: unknown) {
  const v = V.inputRecord(input);
  const primary = V.uuid(v.primary_customer_id,"primary_customer_id"), duplicate = V.uuid(v.duplicate_customer_id,"duplicate_customer_id");
  if (primary === duplicate || !Array.isArray(v.transfer_departments) || v.transfer_departments.length > 5) throw new V.InputValidationError("merge", "Invalid merge selection.");
  const departments = v.transfer_departments.map(d => V.choice(d,"transfer_departments",C.CUSTOMER_DEPARTMENTS));
  if (new Set(departments).size !== departments.length) throw new V.InputValidationError("transfer_departments","Duplicate departments.");
  return callRpc<string>("customers.merge","merge_customers",rpcArgs({primary_customer_id:primary,duplicate_customer_id:duplicate,primary_expected_updated_at:V.timestamp(v.primary_expected_updated_at),duplicate_expected_updated_at:V.timestamp(v.duplicate_expected_updated_at),transfer_departments:departments,reason:V.choice(v.reason,"reason",C.MERGE_REASONS)}),true);
}
