import {noIndex} from "../../../lib/seo";
import {searchRpcArgs} from "../../../lib/search-intent";
import {headers} from "next/headers";
import {domainHostname,validDomain,isPlatformHost} from "../../../lib/site-domains";
import {notFound} from "next/navigation";
import {createClient} from "@supabase/supabase-js";
import {authConfig} from "../../../lib/auth/config";
import {validSiteSlug,type SiteMeta,type SiteCatalog} from "../../../lib/agency-sites";
import {AgencySitePage,type SearchParams} from "../site-page";
export const dynamic="force-dynamic";
export const metadata={title:"Site imobiliário | Núcleo Sites",robots:noIndex};
export default async function Page({params,searchParams}:{params:Promise<{slug:string}>;searchParams:Promise<SearchParams>}){
 const {slug}=await params;const config=authConfig();if(!validSiteSlug(slug)||!config)notFound();
 const c=createClient(config.url,config.key,{auth:{persistSession:false,autoRefreshToken:false,detectSessionInUrl:false},global:{fetch:(input,init)=>fetch(input,{...init,cache:"no-store"})}});
 const r=await c.rpc("nucleo_site_public",{p_slug:slug});if(r.error||!r.data)notFound();
 const host=domainHostname(((await headers()).get("host")??"").split(":")[0]);
 const platforms=(process.env.NUCLEO_PLATFORM_HOSTS??"").split(",").map(domainHostname).filter(Boolean);
 const custom=process.env.NUCLEO_CUSTOM_DOMAINS_ENABLED==="true"&&validDomain(host)&&!isPlatformHost(host,platforms);
 const origin=platforms[0]&&validDomain(platforms[0])?"https://"+platforms[0]:"";
 return <AgencySitePage portalOrigin={custom?origin:""} meta={r.data as SiteMeta} params={await searchParams} path={custom?"/":"/s/"+slug} preview={false} load={async(filters,page)=>{const x=await c.rpc("nucleo_search_public",{p_slug:slug,...searchRpcArgs(filters,page)});if(x.error?.code==="PGRST202"&&!filters.empty&&!filters.categories.length&&!filters.locations.length&&filters.beds===null&&filters.parking===null&&filters.suites===null&&filters.area===null&&filters.maxPrice===null&&!filters.amenities.length){const legacy=await c.rpc("nucleo_site_public_catalog",{p_slug:slug,p_filters:filters.purpose==="all"?{}:{purpose:filters.purpose},p_page:page});return legacy.error?null:legacy.data as SiteCatalog;}return x.error?null:x.data as SiteCatalog;}}/>;
}
