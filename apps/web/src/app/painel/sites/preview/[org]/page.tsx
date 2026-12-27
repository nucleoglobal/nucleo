import {searchRpcArgs} from "../../../../../lib/search-intent";
import {notFound,redirect} from "next/navigation";
import {authClient} from "../../../../../lib/auth/server";
import {isUuid} from "../../../../../lib/panel";
import type {SiteMeta,SiteCatalog} from "../../../../../lib/agency-sites";
import {AgencySitePage,type SearchParams} from "../../../../s/site-page";
export const dynamic="force-dynamic";
export const metadata={title:"Prévia privada | Núcleo Sites",robots:{index:false,follow:false}};
export default async function Page({params,searchParams}:{params:Promise<{org:string}>;searchParams:Promise<SearchParams>}){
 const {org}=await params;if(!isUuid(org))notFound();
 const c=await authClient();if(!c)redirect("/entrar");
 const {data:{user},error}=await c.auth.getUser();if(error||!user?.email_confirmed_at)redirect("/entrar");
 const r=await c.rpc("nucleo_site_preview",{p_org:org});if(r.error||!r.data)notFound();
 return <AgencySitePage meta={r.data as SiteMeta} params={await searchParams} path={"/painel/sites/preview/"+org} preview load={async(filters,page)=>{const x=await c.rpc("nucleo_search_preview",{p_org:org,...searchRpcArgs(filters,page)});if(x.error?.code==="PGRST202"&&!filters.empty&&!filters.categories.length&&!filters.locations.length&&filters.beds===null&&filters.parking===null&&filters.suites===null&&filters.area===null&&filters.maxPrice===null&&!filters.amenities.length){const legacy=await c.rpc("nucleo_site_preview_catalog",{p_org:org,p_filters:filters.purpose==="all"?{}:{purpose:filters.purpose},p_page:page});return legacy.error?null:legacy.data as SiteCatalog;}return x.error?null:x.data as SiteCatalog;}}/>;
}
