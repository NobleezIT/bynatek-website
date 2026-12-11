import type { ReactNode } from "react";
import { requireServiceWorkspace } from "@/lib/services/access";

export default async function Layout({ children }: { children: ReactNode }) {
  await requireServiceWorkspace("professional_services");
  return children;
}
