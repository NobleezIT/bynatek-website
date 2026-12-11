"use client";
import { AdminActionForm } from "@/components/admin/AdminActionForm";
import { useActionState, type ReactNode } from "react";
import type { ServiceActionState } from "@/lib/services/types";
export function CatalogueForm({action, fixed, children, label, back}: {action:(input:unknown)=>Promise<ServiceActionState>; fixed:Record<string,unknown>; children?:ReactNode; label:string; back:string}) {
 const [state,submit,pending] = useActionState(async (_:ServiceActionState,data:FormData) => {
  const values:Record<string,unknown> = Object.fromEntries(data.entries());
  if (data.has("display_order")) values.display_order = Number(data.get("display_order"));
  if (data.has("features")) values.features = String(data.get("features")).split(/\r?\n/).map(s=>s.trim()).filter(Boolean);
  if (data.has("delivery_modes")) values.delivery_modes = String(data.get("delivery_modes")).split(",");
  return action({...values,...fixed});
 },{});
 return (
  <AdminActionForm submit={submit} state={state} pending={pending} label={label} reloadHref={back}>
    {children}
  </AdminActionForm>
 );
}
