
import { requireStaff } from "@/lib/auth/server";

export default async function ProtectedLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  await requireStaff();

  return <>{children}</>;
}
