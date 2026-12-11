import "server-only";

export function serviceWebFormsEnabled() {
  return process.env.BYNATEK_ENABLE_SERVICE_WEB_FORMS === "true";
}
