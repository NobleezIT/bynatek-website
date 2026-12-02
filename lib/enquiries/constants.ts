export const ENQUIRY_CATEGORIES = ["general", "academy", "professional_services", "cac_registration", "it_solutions", "find_an_expert", "finance", "partnership", "other"] as const;
export const ENQUIRY_STATUSES = ["new", "assigned", "in_progress", "awaiting_customer", "resolved", "closed"] as const;
export const MANUAL_ENQUIRY_SOURCES = ["whatsapp", "phone", "email", "walk_in", "other"] as const;
export const ENQUIRY_SOURCES = ["website", ...MANUAL_ENQUIRY_SOURCES] as const;
