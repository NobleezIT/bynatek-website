import Catalogue, {type Params} from "@/components/admin/services/Catalogue";
export default function Page({searchParams}:{searchParams:Params}) { return <Catalogue department="professional_services" kind="categories" searchParams={searchParams}/>; }
