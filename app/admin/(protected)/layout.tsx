
import { requireStaff } from "@/lib/auth/server";
import AdminShell from "@/components/admin/AdminShell";

export default async function ProtectedLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  const staff = await requireStaff();

  return (
    <AdminShell staff={staff}>
      {children}
    </AdminShell>
  );
}
