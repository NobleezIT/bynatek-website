import Link from "next/link";
import { requireRole } from "@/lib/auth/server";
import CustomerForm from "@/components/admin/customers/CustomerForm";
export default async function Page(){await requireRole("super_admin");return <main className="mx-auto max-w-4xl space-y-5"><Link href="/admin/customers" className="text-secondary underline">Back to customers</Link><h1 className="text-3xl font-bold text-primary">Add customer</h1><CustomerForm/></main>}
