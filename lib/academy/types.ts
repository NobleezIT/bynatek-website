import type * as C from "./constants";

export type DifficultyLevels = typeof C.DIFFICULTY_LEVELS[number];

export type CourseStatuses = typeof C.COURSE_STATUSES[number];

export type CohortStatuses = typeof C.COHORT_STATUSES[number];

export type DeliveryModes = typeof C.DELIVERY_MODES[number];

export type AudienceTypes = typeof C.AUDIENCE_TYPES[number];

export type ParticipantTypes = typeof C.PARTICIPANT_TYPES[number];

export type AgeGroups = typeof C.AGE_GROUPS[number];

export type StaffRegistrationSources = typeof C.STAFF_REGISTRATION_SOURCES[number];

export type RegistrationTransitions = typeof C.REGISTRATION_TRANSITIONS[number];

export type CreateAcademyCategoryInput = {
  name: string;
  slug: string;
  description: string | null;
  display_order: number;
};

export type UpdateAcademyCategoryInput = {
  id: string;
  expected_updated_at: string;
  name: string;
  slug: string;
  description: string | null;
  display_order: number;
};

export type SetAcademyCategoryActiveInput = {
  id: string;
  expected_updated_at: string;
  is_active: boolean;
};

export type CreateAcademyCourseInput = {
  category_id: string;
  title: string;
  slug: string;
  short_description: string;
  description: string;
  learning_objectives: string[];
  curriculum: unknown[];
  prerequisites: string | null;
  difficulty_level: string;
  default_duration_hours: number | null;
  default_fee: string | number | null;
};

export type UpdateAcademyCourseInput = {
  id: string;
  expected_updated_at: string;
  category_id: string;
  title: string;
  slug: string;
  short_description: string;
  description: string;
  learning_objectives: string[];
  curriculum: unknown[];
  prerequisites: string | null;
  difficulty_level: string;
  default_duration_hours: number | null;
  default_fee: string | number | null;
};

export type SetAcademyCourseStatusInput = {
  id: string;
  expected_updated_at: string;
  status: string;
};

export type CreateAcademyCohortInput = {
  course_id: string;
  cohort_reference: string;
  name: string;
  delivery_mode: string;
  audience_type: string;
  start_date: string | null;
  end_date: string | null;
  registration_opens_at: string | null;
  registration_closes_at: string | null;
  schedule: string | null;
  venue: string | null;
  capacity: number;
  fee: string | number;
  instalments_allowed: boolean;
  minimum_initial_payment: string | number;
  payment_deadline: string | null;
  reservation_duration_hours: number;
};

export type UpdateAcademyCohortInput = {
  id: string;
  expected_updated_at: string;
  name: string;
  delivery_mode: string;
  audience_type: string;
  start_date: string | null;
  end_date: string | null;
  registration_opens_at: string | null;
  registration_closes_at: string | null;
  schedule: string | null;
  venue: string | null;
  capacity: number;
  fee: string | number;
  instalments_allowed: boolean;
  minimum_initial_payment: string | number;
  payment_deadline: string | null;
  reservation_duration_hours: number;
};

export type SetAcademyCohortStatusInput = {
  id: string;
  expected_updated_at: string;
  status: string;
  cancellation_reason: string | null;
};

export type CreateAcademyParticipantInput = {
  customer_id: string;
  individual_customer_id: string | null;
  participant_type: string;
  participant_name: string | null;
  age_group: string;
  guardian_relationship: string | null;
};

export type UpdateAcademyParticipantInput = {
  id: string;
  expected_updated_at: string;
  participant_name: string | null;
  age_group: string;
  guardian_relationship: string | null;
};

export type SetAcademyParticipantActiveInput = {
  id: string;
  expected_updated_at: string;
  is_active: boolean;
  reason: string | null;
};

export type CreateAcademyRegistrationInput = {
  cohort_id: string;
  registration_type: string;
  full_name: string;
  organisation_name: string | null;
  email: string | null;
  phone: string | null;
  participant_name: string | null;
  age_group: string;
  guardian_relationship: string | null;
  privacy_version: string;
  privacy_at: string;
  consent_version: string | null;
  consent_at: string | null;
  consent_name: string | null;
  source: string;
  group_id: string | null;
  submission_id: string | null;
};

export type LinkAcademyRegistrationCustomerInput = {
  id: string;
  expected_updated_at: string;
  customer_id: string | null;
  request_id: string | null;
};

export type LinkAcademyRegistrationParticipantInput = {
  id: string;
  expected_updated_at: string;
  participant_id: string;
};

export type TransitionAcademyRegistrationInput = {
  id: string;
  expected_updated_at: string;
  status: string;
  notes: string | null;
};
