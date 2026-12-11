import "server-only";
import { fromWatInput } from "@/lib/admin/date-time";
import { callRpc, rpcArgs } from "@/lib/customers/rpc";
import { requirePermission } from "@/lib/auth/server";
import { inputRecord } from "@/lib/customers/validation";
import { validateField, readArgs } from "./validation";
import type { ServiceRow } from "./types";

export async function createServiceCategory(input: unknown): Promise<string> {
  await requirePermission("services.catalog.manage");
  const v = inputRecord(input);
  const args = {
    department: validateField(v.department, "department", "text"),
    name: validateField(v.name, "name", "text"),
    slug: validateField(v.slug, "slug", "text"),
    description: validateField(v.description, "description", "text"),
    display_order: validateField(v.display_order, "display_order", "integer"),
  };
  return callRpc<string>("services.catalog.manage", "create_service_category", rpcArgs(args));
}

export async function updateServiceCategory(input: unknown): Promise<string> {
  await requirePermission("services.catalog.manage");
  const v = inputRecord(input);
  const args = {
    id: validateField(v.id, "id", "uuid"),
    expected_updated_at: validateField(v.expected_updated_at, "expected_updated_at", "timestamptz"),
    name: validateField(v.name, "name", "text"),
    slug: validateField(v.slug, "slug", "text"),
    description: validateField(v.description, "description", "text"),
    display_order: validateField(v.display_order, "display_order", "integer"),
  };
  return callRpc<string>("services.catalog.manage", "update_service_category", rpcArgs(args));
}

export async function createServiceCatalogEntry(input: unknown): Promise<string> {
  await requirePermission("services.catalog.manage");
  const v = inputRecord(input);
  const args = {
    department: validateField(v.department, "department", "text"),
    category_id: validateField(v.category_id, "category_id", "uuid"),
    name: validateField(v.name, "name", "text"),
    slug: validateField(v.slug, "slug", "text"),
    description: validateField(v.description, "description", "text"),
    display_order: validateField(v.display_order, "display_order", "integer"),
    features: validateField(v.features, "features", "text[]"),
    form_template: validateField(v.form_template, "form_template", "text"),
    delivery_modes: validateField(v.delivery_modes, "delivery_modes", "text[]"),
  };
  return callRpc<string>("services.catalog.manage", "create_service_catalog_entry", rpcArgs(args));
}

export async function updateServiceCatalogEntry(input: unknown): Promise<string> {
  await requirePermission("services.catalog.manage");
  const v = inputRecord(input);
  const args = {
    id: validateField(v.id, "id", "uuid"),
    expected_updated_at: validateField(v.expected_updated_at, "expected_updated_at", "timestamptz"),
    category_id: validateField(v.category_id, "category_id", "uuid"),
    name: validateField(v.name, "name", "text"),
    slug: validateField(v.slug, "slug", "text"),
    description: validateField(v.description, "description", "text"),
    display_order: validateField(v.display_order, "display_order", "integer"),
    features: validateField(v.features, "features", "text[]"),
    form_template: validateField(v.form_template, "form_template", "text"),
    delivery_modes: validateField(v.delivery_modes, "delivery_modes", "text[]"),
  };
  return callRpc<string>("services.catalog.manage", "update_service_catalog_entry", rpcArgs(args));
}

export async function setServiceCategoryActive(input: unknown): Promise<string> {
  await requirePermission("services.catalog.manage");
  const v = inputRecord(input);
  const args = {
    id: validateField(v.id, "id", "uuid"),
    expected_updated_at: validateField(v.expected_updated_at, "expected_updated_at", "timestamptz"),
    is_active: validateField(v.is_active, "is_active", "boolean"),
  };
  return callRpc<string>("services.catalog.manage", "set_service_category_active", rpcArgs(args));
}

export async function setServiceCatalogStatus(input: unknown): Promise<string> {
  await requirePermission("services.catalog.manage");
  const v = inputRecord(input);
  const args = {
    id: validateField(v.id, "id", "uuid"),
    expected_updated_at: validateField(v.expected_updated_at, "expected_updated_at", "timestamptz"),
    status: validateField(v.status, "status", "text"),
  };
  return callRpc<string>("services.catalog.manage", "set_service_catalog_status", rpcArgs(args));
}

export async function createServiceRequest(input: unknown): Promise<string> {
  await requirePermission("services.requests.manage");
  const v = inputRecord(input);
  const args = {
    department: validateField(v.department, "department", "text"),
    service_id: validateField(v.service_id, "service_id", "uuid"),
    submitted_customer_type: validateField(v.submitted_customer_type, "submitted_customer_type", "text"),
    submitted_full_name: validateField(v.submitted_full_name, "submitted_full_name", "text"),
    submitted_organisation_name: validateField(v.submitted_organisation_name, "submitted_organisation_name", "text"),
    submitted_email: validateField(v.submitted_email, "submitted_email", "text"),
    submitted_phone: validateField(v.submitted_phone, "submitted_phone", "text"),
    description: validateField(v.description, "description", "text"),
    request_details: validateField(v.request_details, "request_details", "jsonb"),
    delivery_mode: validateField(v.delivery_mode, "delivery_mode", "text"),
    delivery_state: validateField(v.delivery_state, "delivery_state", "text"),
    delivery_city: validateField(v.delivery_city, "delivery_city", "text"),
    preferred_date: validateField(v.preferred_date, "preferred_date", "date"),
    estimated_budget: validateField(v.estimated_budget, "estimated_budget", "numeric"),
    privacy_notice_version: validateField(v.privacy_notice_version, "privacy_notice_version", "text"),
    privacy_acknowledged_at: validateField(v.privacy_acknowledged_at, "privacy_acknowledged_at", "timestamptz"),
  };
  return callRpc<string>("services.requests.manage", "create_service_request", rpcArgs(args));
}

export async function reviewServiceRequest(input: unknown): Promise<string> {
  await requirePermission("services.requests.manage");
  const v = inputRecord(input);
  const args = {
    id: validateField(v.id, "id", "uuid"),
    expected_updated_at: validateField(v.expected_updated_at, "expected_updated_at", "timestamptz"),
    status: validateField(v.status, "status", "text"),
    reason: validateField(v.reason, "reason", "text"),
  };
  return callRpc<string>("services.requests.manage", "review_service_request", rpcArgs(args));
}

export async function linkServiceRequestCustomer(input: unknown): Promise<string> {
  await requirePermission("services.requests.manage");
  const v = inputRecord(input);
  const args = {
    id: validateField(v.id, "id", "uuid"),
    expected_updated_at: validateField(v.expected_updated_at, "expected_updated_at", "timestamptz"),
    customer_id: validateField(v.customer_id, "customer_id", "uuid"),
  };
  return callRpc<string>("services.requests.manage", "link_service_request_customer", rpcArgs(args));
}

export async function registerServiceRequestCustomer(input: unknown): Promise<string> {
  await requirePermission("services.requests.manage");
  const v = inputRecord(input);
  const args = {
    id: validateField(v.id, "id", "uuid"),
    expected_updated_at: validateField(v.expected_updated_at, "expected_updated_at", "timestamptz"),
  };
  return callRpc<string>("services.requests.manage", "register_service_request_customer", rpcArgs(args));
}

export async function addServiceRequestNote(input: unknown): Promise<string> {
  await requirePermission("services.requests.manage");
  const v = inputRecord(input);
  const args = {
    id: validateField(v.id, "id", "uuid"),
    expected_updated_at: validateField(v.expected_updated_at, "expected_updated_at", "timestamptz"),
    note_type: validateField(v.note_type, "note_type", "text"),
    note: validateField(v.note, "note", "text"),
  };
  return callRpc<string>("services.requests.manage", "add_service_request_note", rpcArgs(args));
}

export async function createServiceQuotation(input: unknown): Promise<string> {
  await requirePermission("services.quotations.manage");
  const v = inputRecord(input);
  const args = {
    id: validateField(v.id, "id", "uuid"),
    expected_updated_at: validateField(v.expected_updated_at, "expected_updated_at", "timestamptz"),
    scope: validateField(v.scope, "scope", "text"),
    timeframe: validateField(v.timeframe, "timeframe", "text"),
    terms: validateField(v.terms, "terms", "text"),
    payment_terms: validateField(v.payment_terms, "payment_terms", "text"),
    valid_until: validateField(v.valid_until, "valid_until", "timestamptz"),
  };
  return callRpc<string>("services.quotations.manage", "create_service_quotation", rpcArgs(args));
}

export async function saveServiceQuotationDraft(input: unknown): Promise<string> {
  await requirePermission("services.quotations.manage");
  const v = inputRecord(input);
  const args = {
    id: validateField(v.id, "id", "uuid"),
    expected_updated_at: validateField(v.expected_updated_at, "expected_updated_at", "timestamptz"),
    scope: validateField(v.scope, "scope", "text"),
    timeframe: validateField(v.timeframe, "timeframe", "text"),
    terms: validateField(v.terms, "terms", "text"),
    payment_terms: validateField(v.payment_terms, "payment_terms", "text"),
    valid_until: validateField(v.valid_until, "valid_until", "timestamptz"),
    items: validateField(v.items, "items", "jsonb"),
    discount: validateField(v.discount, "discount", "numeric"),
    tax: validateField(v.tax, "tax", "numeric"),
    initial: validateField(v.initial, "initial", "numeric"),
  };
  return callRpc<string>("services.quotations.manage", "save_service_quotation_draft", rpcArgs(args));
}

export async function prepareAndIssueServiceQuotation(input: unknown): Promise<string> {
  const v = inputRecord(input);
  const args = {
    id: validateField(v.id, "id", "uuid"),
    expected_updated_at: validateField(v.expected_updated_at, "expected_updated_at", "timestamptz"),
    draft_id: validateField(v.draft_id, "id_filter", "uuid"),
    draft_updated_at: v.draft_id ? validateField(v.draft_updated_at, "draft_updated_at", "timestamptz") : null,
    scope: validateField(v.scope, "scope", "text"),
    timeframe: validateField(v.timeframe, "timeframe", "text"),
    terms: validateField(v.terms, "terms", "text"),
    payment_terms: validateField(v.payment_terms, "payment_terms", "text"),
    valid_until: validateField(fromWatInput(typeof v.valid_until_local === "string" ? v.valid_until_local : "", ""), "valid_until", "timestamptz"),
    items: validateField(v.items, "items", "jsonb"),
    discount: validateField(v.discount, "discount", "numeric"),
    tax: validateField(v.tax, "tax", "numeric"),
    initial: validateField(v.initial, "initial", "numeric"),
  };
  return callRpc<string>("services.quotations.manage", "prepare_and_issue_service_quotation", rpcArgs(args));
}

export async function confirmAndAllocateServicePayment(input: unknown): Promise<string> {
  const v = inputRecord(input);
  return callRpc<string>("services.payments.verify", "confirm_and_allocate_service_payment", rpcArgs({
    id: validateField(v.id, "id", "uuid"),
    expected_updated_at: validateField(v.expected_updated_at, "expected_updated_at", "timestamptz"),
    quotation_id: validateField(v.quotation_id, "quotation_id", "uuid"),
    submission_id: validateField(v.submission_id, "submission_id", "uuid"),
    amount: validateField(v.amount, "amount", "numeric"),
    notes: validateField(v.notes, "notes", "text"),
  }), true);
}

export async function issueServiceQuotation(input: unknown): Promise<string> {
  await requirePermission("services.quotations.manage");
  const v = inputRecord(input);
  const args = {
    id: validateField(v.id, "id", "uuid"),
    expected_updated_at: validateField(v.expected_updated_at, "expected_updated_at", "timestamptz"),
  };
  return callRpc<string>("services.quotations.manage", "issue_service_quotation", rpcArgs(args));
}

export async function resolveServiceQuotation(input: unknown): Promise<string> {
  await requirePermission("services.quotations.manage");
  const v = inputRecord(input);
  const args = {
    id: validateField(v.id, "id", "uuid"),
    expected_updated_at: validateField(v.expected_updated_at, "expected_updated_at", "timestamptz"),
    status: validateField(v.status, "status", "text"),
    reason: validateField(v.reason, "reason", "text"),
    method: validateField(v.method, "method", "text"),
    evidence: validateField(v.evidence, "evidence", "text"),
  };
  return callRpc<string>("services.quotations.manage", "resolve_service_quotation", rpcArgs(args));
}

export async function transitionServiceDelivery(input: unknown): Promise<string> {
  await requirePermission("services.delivery.manage");
  const v = inputRecord(input);
  const args = {
    id: validateField(v.id, "id", "uuid"),
    expected_updated_at: validateField(v.expected_updated_at, "expected_updated_at", "timestamptz"),
    status: validateField(v.status, "status", "text"),
    reason: validateField(v.reason, "reason", "text"),
  };
  return callRpc<string>("services.delivery.manage", "transition_service_delivery", rpcArgs(args));
}

export async function addServiceDeliveryNote(input: unknown): Promise<string> {
  await requirePermission("services.delivery.manage");
  const v = inputRecord(input);
  const args = {
    id: validateField(v.id, "id", "uuid"),
    expected_updated_at: validateField(v.expected_updated_at, "expected_updated_at", "timestamptz"),
    note: validateField(v.note, "note", "text"),
  };
  return callRpc<string>("services.delivery.manage", "add_service_delivery_note", rpcArgs(args));
}

export async function recordServicePayment(input: unknown): Promise<string> {
  await requirePermission("services.payments.record");
  const v = inputRecord(input);
  const args = {
    submission_id: validateField(v.submission_id, "submission_id", "uuid"),
    customer_id: validateField(v.customer_id, "customer_id", "uuid"),
    department: validateField(v.department, "department", "text"),
    amount: validateField(v.amount, "amount", "numeric"),
    method: validateField(v.method, "method", "text"),
    transaction_reference: validateField(v.transaction_reference, "transaction_reference", "text"),
    date: validateField(v.date, "date", "date"),
    notes: validateField(v.notes, "notes", "text"),
  };
  return callRpc<string>("services.payments.record", "record_service_payment", rpcArgs(args));
}

export async function verifyServicePayment(input: unknown): Promise<string> {
  await requirePermission("services.payments.verify");
  const v = inputRecord(input);
  const args = {
    id: validateField(v.id, "id", "uuid"),
    expected_updated_at: validateField(v.expected_updated_at, "expected_updated_at", "timestamptz"),
    decision: validateField(v.decision, "decision", "text"),
    notes: validateField(v.notes, "notes", "text"),
  };
  return callRpc<string>("services.payments.verify", "verify_service_payment", rpcArgs(args));
}

export async function allocateServicePayment(input: unknown): Promise<string> {
  await requirePermission("services.payments.allocate");
  const v = inputRecord(input);
  const args = {
    id: validateField(v.id, "id", "uuid"),
    quotation_id: validateField(v.quotation_id, "quotation_id", "uuid"),
    submission_id: validateField(v.submission_id, "submission_id", "uuid"),
    amount: validateField(v.amount, "amount", "numeric"),
    notes: validateField(v.notes, "notes", "text"),
  };
  return callRpc<string>("services.payments.allocate", "allocate_service_payment", rpcArgs(args));
}

export async function reverseServicePayment(input: unknown): Promise<string> {
  await requirePermission("services.payments.reverse");
  const v = inputRecord(input);
  const args = {
    id: validateField(v.id, "id", "uuid"),
    expected_updated_at: validateField(v.expected_updated_at, "expected_updated_at", "timestamptz"),
    submission_id: validateField(v.submission_id, "submission_id", "uuid"),
    amount: validateField(v.amount, "amount", "numeric"),
    date: validateField(v.date, "date", "date"),
    reason: validateField(v.reason, "reason", "text"),
    allocations: validateField(v.allocations, "allocations", "jsonb"),
  };
  return callRpc<string>("services.payments.reverse", "reverse_service_payment", rpcArgs(args));
}
