import Catalogue, {type Params} from "@/components/admin/services/Catalogue";
export default function Page({searchParams}:{searchParams:Params}) { return <Catalogue department="it_solutions" kind="catalogue" searchParams={searchParams}/>; }
