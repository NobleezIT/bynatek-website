import "server-only";
import { callRpc, rpcArgs } from "@/lib/customers/rpc";
import { requirePermission } from "@/lib/auth/server";
import { inputRecord } from "@/lib/customers/validation";
import { validateField, readArgs } from "./validation";
import type { ServiceRow } from "./types";

export async function listServiceCategories(input: unknown): Promise<ServiceRow[]> {
  await requirePermission("services.catalog.manage");
  const args = readArgs(input);
  return callRpc<ServiceRow[]>("services.catalog.manage", "list_service_categories", rpcArgs(args));
}

export async function listServiceCatalog(input: unknown): Promise<ServiceRow[]> {
  await requirePermission("services.catalog.manage");
  const args = readArgs(input);
  return callRpc<ServiceRow[]>("services.catalog.manage", "list_service_catalog", rpcArgs(args));
}

export async function listServiceRequests(input: unknown): Promise<ServiceRow[]> {
  await requirePermission("services.requests.view");
  const args = readArgs(input);
  return callRpc<ServiceRow[]>("services.requests.view", "list_service_requests", rpcArgs(args));
}

export async function listServiceRequestNotes(input: unknown): Promise<ServiceRow[]> {
  await requirePermission("services.requests.view");
  const args = readArgs(input);
  return callRpc<ServiceRow[]>("services.requests.view", "list_service_request_notes", rpcArgs(args));
}

export async function listServiceQuotations(input: unknown): Promise<ServiceRow[]> {
  await requirePermission("services.requests.view");
  const args = readArgs(input);
  return callRpc<ServiceRow[]>("services.requests.view", "list_service_quotations", rpcArgs(args));
}

export async function listServiceQuotationItems(input: unknown): Promise<ServiceRow[]> {
  await requirePermission("services.requests.view");
  const args = readArgs(input);
  return callRpc<ServiceRow[]>("services.requests.view", "list_service_quotation_items", rpcArgs(args));
}

export async function listServicePayments(input: unknown): Promise<ServiceRow[]> {
  await requirePermission("services.finance.view");
  const args = readArgs(input);
  return callRpc<ServiceRow[]>("services.finance.view", "list_service_payments", rpcArgs(args));
}

export async function listServicePaymentAllocations(input: unknown): Promise<ServiceRow[]> {
  await requirePermission("services.finance.view");
  const args = readArgs(input);
  return callRpc<ServiceRow[]>("services.finance.view", "list_service_payment_allocations", rpcArgs(args));
}

export async function listServiceFinancialSummaries(input: unknown): Promise<ServiceRow[]> {
  await requirePermission("services.finance.view");
  const args = readArgs(input);
  return callRpc<ServiceRow[]>("services.finance.view", "list_service_financial_summaries", rpcArgs(args));
}
