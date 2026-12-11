import Requests from "@/components/admin/services/Requests";
import type { Params } from "@/components/admin/services/Catalogue";
export default function Page({searchParams}:{searchParams:Params}) { return <Requests department="it_solutions" searchParams={searchParams}/>; }
