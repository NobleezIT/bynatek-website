import type { ReactNode } from "react";
import { requireServiceWorkspace } from "@/lib/services/access";

export default async function Layout({ children }: { children: ReactNode }) {
  await requireServiceWorkspace("it_solutions");
  return children;
}
