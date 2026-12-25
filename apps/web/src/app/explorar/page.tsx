import {publicCatalog,publicRegions} from "../../lib/catalog-server";
import {parseCatalogQuery,type CatalogFilters} from "../../lib/catalog";
import {LiveExplore} from "./live-explore";
export const dynamic="force-dynamic";
export const metadata={title:"Explorar imóveis | Núcleo",robots:{index:false,follow:false}};
export default async function Page({searchParams}:{searchParams:Promise<{purpose?:string;q?:string;location?:string;page?:string}>}){
 const params=await searchParams;
 const purpose=params.purpose==="sale"||params.purpose==="rent"?params.purpose:"all";
 const q=typeof params.q==="string"?params.q.slice(0,400):"";
 const location=typeof params.location==="string"?params.location.slice(0,200).trim():"";
 const parsed=parseCatalogQuery(q);
 const filters:Partial<CatalogFilters>={...parsed,location:location||parsed.location,purpose:purpose==="all"?null:purpose};
 const p=Number(params.page??"1"),page=Number.isSafeInteger(p)&&p>0&&p<=416667?p:1;
 const [result,regions]=await Promise.all([publicCatalog({...filters,offset:(page-1)*24}),publicRegions()]);
 return <LiveExplore result={result} regions={regions} purpose={purpose} q={q} location={location} page={page} filters={filters}/>;
}
