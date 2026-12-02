import Link from "next/link";
import { requireRole } from "@/lib/auth/server";
import { getCustomerDetails } from "@/lib/customers/server";
import { CustomerOperationError } from "@/lib/customers/rpc";
import { InputValidationError } from "@/lib/customers/validation";
import CustomerForm from "@/components/admin/customers/CustomerForm";
export default async function Page({params}:{params:Promise<{id:string}>}){await requireRole("super_admin");const {id}=await params;try{const c=await getCustomerDetails(id);if(c.access_level!=="full"||c.status==="archived")return <p>Customer cannot be edited.</p>;return <main className="mx-auto max-w-4xl space-y-5"><Link href={`/admin/customers/${id}`} className="text-secondary underline">Back to customer</Link><h1 className="text-3xl font-bold text-primary">Edit customer</h1><CustomerForm customer={c}/></main>}catch(e){if(e instanceof CustomerOperationError||e instanceof InputValidationError)return <p role="alert">Customer unavailable.</p>;throw e}}
