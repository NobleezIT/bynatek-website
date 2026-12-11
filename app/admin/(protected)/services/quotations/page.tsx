import Operations from "@/components/admin/services/Operations";
import type {Params} from "@/components/admin/services/Catalogue";
export default function Page({searchParams}:{searchParams:Params}){return <Operations department="professional_services" mode="quotations" searchParams={searchParams}/>;}
