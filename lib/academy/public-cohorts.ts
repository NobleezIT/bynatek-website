import "server-only";

export function publicAcademyCohortIds() {
  return new Set(
    (process.env.BYNATEK_PUBLIC_ACADEMY_COHORT_IDS ?? "")
      .split(",")
      .map(id => id.trim().toLowerCase())
      .filter(Boolean),
  );
}

export function isPublicAcademyCohortApproved(cohortId: string) {
  return publicAcademyCohortIds().has(cohortId.toLowerCase());
}
