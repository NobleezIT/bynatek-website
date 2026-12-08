import "server-only";
import { inputRecord, text, contact, choice, uuid, InputValidationError } from "@/lib/customers/validation";
export function validatePublicRegistration(value: unknown) {
 const v=inputRecord(value);
 const type=choice(v.registration_type,"registration_type",["individual","guardian_assisted"] as const);
 const guardian=type==="guardian_assisted";
 if(v.privacy_acknowledged!==true || (guardian && v.guardian_consent!==true) || (!guardian && v.adult_confirmed!==true)) throw new InputValidationError("consent","Confirm the required acknowledgements.");
 return { submission_id:uuid(v.submission_id,"submission_id"),cohort_id:uuid(v.cohort_id,"cohort_id"),type,name:text(v.full_name,"full_name",150,true),...contact(v),participant:guardian?text(v.participant_name,"participant_name",150,true):null,age:guardian?choice(v.age_group,"age_group",["under_13","13_to_17"] as const):"adult",relationship:guardian?text(v.relationship,"relationship",100,true):null,consent:guardian };
}
