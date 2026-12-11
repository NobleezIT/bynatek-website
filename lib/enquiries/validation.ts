import "server-only";
import { inputRecord, text, contact, choice, optionalChoice, uuid, pagination, InputValidationError } from "../customers/validation";
import { getPreIntakeCourse } from "../academy/pre-intake";
import { CUSTOMER_DEPARTMENTS } from "../customers/constants";
import { ENQUIRY_CATEGORIES, ENQUIRY_STATUSES, MANUAL_ENQUIRY_SOURCES } from "./constants";
import type { EnquiryInput, ManualEnquiryInput, PublicEnquiryInput, EnquiryFilters } from "./types";
export function validateEnquiryInput(value: unknown): EnquiryInput {
  const v = inputRecord(value);
  return { full_name: text(v.full_name, "full_name", 150, true), ...contact(v), category: choice(v.category, "category", ENQUIRY_CATEGORIES), subject: text(v.subject, "subject", 150, true), message: text(v.message, "message", 3000, true) };
}
export function validateManualEnquiry(value: unknown): ManualEnquiryInput {
  const v = inputRecord(value);
  return { ...validateEnquiryInput(v), source: choice(v.source, "source", MANUAL_ENQUIRY_SOURCES) };
}
export function validatePublicEnquiry(value: unknown): PublicEnquiryInput {
  const v = inputRecord(value);
  if (v.privacy_acknowledged !== true) throw new InputValidationError("privacy_acknowledged", "Acknowledge the privacy notice.");
  return { ...validateEnquiryInput(v), submission_id: uuid(v.submission_id, "submission_id"), privacy_acknowledged: true };
}
export function validatePublicAcademyApplication(value: unknown): PublicEnquiryInput {
  const v = inputRecord(value);
  const course = getPreIntakeCourse(v.course);
  if (!course) throw new InputValidationError("course", "This course is not open for applications.");
  const format = choice(v.format, "format", course.formats);
  const data = validatePublicEnquiry({
    ...v,
    category: "academy",
    subject: `Course application: ${course.title}`,
    message: `Pre-intake application. Preferred format: ${format}. Schedule and payment to be confirmed via WhatsApp.`,
  });
  if (!data.phone) throw new InputValidationError("phone", "Enter a WhatsApp number for follow-up.");
  return data;
}

export function validateEnquiryFilters(value: unknown): EnquiryFilters {
  const v = inputRecord(value);
  return { ...pagination(v), search: text(v.search, "search", 150), status: optionalChoice(v.status, "status", ENQUIRY_STATUSES), department: optionalChoice(v.department, "department", CUSTOMER_DEPARTMENTS) };
}
