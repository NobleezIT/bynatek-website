import "server-only";
import { callRpc, rpcArgs } from "./rpc";
import * as V from "./validation";
import type * as T from "./types";
export async function listRegistrationRequests(input: unknown = {}) {
  const values = V.inputRecord(input);
  const reviewOnly = values.status === "review_required";
  const filters = V.validateRegistrationFilters({
    ...values,
    status: reviewOnly ? null : values.status,
  });
  return callRpc<T.RegistrationRequest[]>(
    "customers.create",
    "list_customer_registration_requests",
    rpcArgs({
      ...filters,
      status: reviewOnly ? "review_required" : filters.status,
    }),
  );
}

export async function submitCustomerRegistration(input: unknown) {
  const values = V.inputRecord(input);
  return callRpc<{
    request_id: string;
    status: T.RegistrationRequest["status"];
  }>(
    "customers.create",
    "resolve_staff_customer_registration",
    rpcArgs({
      ...V.validateRegistrationInput(values),
      submission_key: V.uuid(values.submission_key, "submission_key"),
      customer_reference: V.text(
        values.customer_reference,
        "customer_reference",
        27,
      ),
    }),
  );
}

export async function decideRegistrationException(
  input: unknown,
  approve: boolean,
) {
  const values = V.inputRecord(input);
  return callRpc<string>(
    "customers.update",
    "decide_customer_registration_exception",
    rpcArgs({
      request_id: V.uuid(values.request_id, "request_id"),
      expected_updated_at: V.timestamp(values.expected_updated_at),
      review_notes: V.text(values.review_notes, "review_notes", 2000, true),
      approve,
      ...(approve
        ? {
            existing_customer_id: V.optionalUuid(
              values.existing_customer_id,
              "existing_customer_id",
            ),
            ...V.validateDuplicateConfirmation(values),
          }
        : {}),
    }),
    true,
  );
}
export async function cancelRegistration(input: unknown) {
  const v = V.inputRecord(input);
  return callRpc<string>(
    "customers.create",
    "cancel_customer_registration",
    rpcArgs({
      request_id: V.uuid(v.request_id, "request_id"),
      expected_updated_at: V.timestamp(v.expected_updated_at),
    }),
    false,
  );
}
