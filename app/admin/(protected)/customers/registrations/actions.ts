"use server";

import { randomUUID } from "node:crypto";
import { revalidatePath } from "next/cache";
import { requirePermission, requireRole } from "@/lib/auth/server";
import * as registrations from "@/lib/customers/registrations";
import { getCustomerDuplicateReview } from "@/lib/customers/server";
import { CustomerOperationError } from "@/lib/customers/rpc";
import { InputValidationError } from "@/lib/customers/validation";
import type { DuplicateReview } from "@/lib/customers/types";

export type State = {
  error?: string;
  success?: string;
  review?: DuplicateReview;
  submissionKey?: string;
};

export async function registrationAction(
  previous: State,
  form: FormData,
): Promise<State> {
  await requirePermission("customers.create");
  const values = Object.fromEntries(form.entries());
  let result: State = { success: "Operation completed." };
  try {
    switch (values.intent) {
      case "submit": {
        const registration =
          await registrations.submitCustomerRegistration(values);
        result = {
          submissionKey: randomUUID(),
          success:
            registration.status === "approved"
              ? "Customer registration resolved."
              : registration.status === "pending" ||
                  registration.status === "under_review"
                ? "Registration sent for identity review."
                : "This submission has already been processed.",
        };
        break;
      }
      case "cancel":
        await registrations.cancelRegistration(values);
        result.success = "Registration cancelled.";
        break;
      case "review": {
        await requireRole("super_admin");
        const [request] = await registrations.listRegistrationRequests({
          request_id: values.request_id,
        });
        if (
          !request ||
          !["pending", "under_review"].includes(request.status) ||
          request.updated_at !== values.expected_updated_at
        ) {
          return {
            error: "Registration changed or is unavailable. Reload the page.",
          };
        }
        return { review: await getCustomerDuplicateReview(request) };
      }
      case "approve":
      case "reject":
        await registrations.decideRegistrationException(
          values,
          values.intent === "approve",
        );
        result.success =
          values.intent === "approve"
            ? "Registration approved."
            : "Registration rejected.";
        break;
      default:
        return {
          error: "Invalid operation.",
          submissionKey: previous.submissionKey,
        };
    }
  } catch (error) {
    if (
      error instanceof CustomerOperationError ||
      error instanceof InputValidationError
    ) {
      return {
        error: error.message,
        submissionKey: previous.submissionKey,
        review:
          error instanceof CustomerOperationError && error.code === "40001"
            ? undefined
            : previous.review,
      };
    }
    throw error;
  }
  revalidatePath("/admin");
  revalidatePath("/admin/customers");
  revalidatePath("/admin/customers/registrations");
  return result;
}
