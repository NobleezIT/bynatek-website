/** Presentation only: never use formatted values for concurrency tokens. */
export const ADMIN_TIME_ZONE = "Africa/Lagos";
const dateFormat = new Intl.DateTimeFormat("en-GB", {day:"2-digit",month:"short",year:"numeric",timeZone:"UTC"});
const localFormat = new Intl.DateTimeFormat("en-GB", {day:"2-digit",month:"short",year:"numeric",timeZone:ADMIN_TIME_ZONE});
const timeFormat = new Intl.DateTimeFormat("en-US", {hour:"numeric",minute:"2-digit",hour12:true,timeZone:ADMIN_TIME_ZONE});
const inputFormat = new Intl.DateTimeFormat("en-GB", {year:"numeric",month:"2-digit",day:"2-digit",hour:"2-digit",minute:"2-digit",hourCycle:"h23",timeZone:ADMIN_TIME_ZONE});
export function formatAdminValue(key:string, value:unknown):string {
 if(value==null || value==="") return "—";
 if(typeof value!=="string") return String(value);
 if(!(/_at$|_date$/.test(key)||key==="payment_deadline")) return value;
 const d=new Date(value); if(!Number.isFinite(d.getTime())) return value;
 if(/^\d{4}-\d{2}-\d{2}$/.test(value)) return dateFormat.format(d);
 return `${localFormat.format(d)}, ${timeFormat.format(d)}`;
}
export function toWatInput(value:string):string {
 if(!value) return "";
 const d=new Date(value); if(!Number.isFinite(d.getTime())) return "";
 const parts=inputFormat.formatToParts(d);
 const p=(key:string)=>parts.find(x=>x.type===key)?.value??"";
 return `${p("year")}-${p("month")}-${p("day")}T${p("hour")}:${p("minute")}`;
}
/** Nigeria uses UTC+01:00 for the contemporary scheduling dates in this application. */
export function fromWatInput(local:string, original:string):string {
 if(local===toWatInput(original)) return original;
 return local ? `${local}:00+01:00` : "";
}
