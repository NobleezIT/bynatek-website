export type ServiceDepartment = "professional_services" | "it_solutions";
export type ServiceRow = Record<string, unknown>;
export type ServiceActionState = { error?: string; field?: string; success?: string; id?: string };
