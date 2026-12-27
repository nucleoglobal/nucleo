import {searchLocationRegions} from "./site-locations";
import {createClient} from "@supabase/supabase-js";
import {authConfig} from "./auth/config";
import {type CatalogDetail,type CatalogFilters,type CatalogResult,type CatalogRegion,type PublicAddress} from "./catalog";
function publicClient(){
 const config=authConfig();if(!config)return null;
 return createClient(config.url,config.key,{auth:{persistSession:false,autoRefreshToken:false,detectSessionInUrl:false},global:{fetch:(input,init)=>fetch(input,{...init,cache:"no-store"})}});
}
type AddressRow=PublicAddress&{group_id:string;purpose:string;requested_advertiser:string|null};
async function publicAddresses(refs:{group_id:string;purpose:string;advertiser_id:string|null}[]){
 const c=publicClient();if(!c||!refs.length)return [];
 const {data,error}=await c.rpc("nucleo_public_addresses",{p_refs:refs});return error||!Array.isArray(data)?[]:data as AddressRow[];
}
async function withAddresses(result:CatalogResult):Promise<CatalogResult>{
 const addresses=await publicAddresses(result.items.map(p=>({group_id:p.id,purpose:p.purpose,advertiser_id:p.matched_offer_id??null})));
 return {...result,items:result.items.map(p=>{const a=addresses.find(r=>r.group_id===p.id&&r.purpose===p.purpose&&r.requested_advertiser===(p.matched_offer_id??null));return a?{...p,address:addressFields(a)}:p;})};
}
function addressFields(a:AddressRow):PublicAddress{return {street:a.street,street_number:a.street_number,postal_code:a.postal_code,neighborhood:a.neighborhood,city:a.city,uf:a.uf};}
export async function publicCatalog(filters:Partial<CatalogFilters>={}):Promise<CatalogResult|null>{
 const client=publicClient();if(!client)return null;
 const {data,error}=await client.rpc("nucleo_public_catalog",{p_purpose:filters.purpose??null,p_category:filters.category??null,p_location:filters.location??null,p_min_bedrooms:filters.bedrooms??null,p_min_parking:filters.parking??null,p_max_price:filters.price??null,p_offset:filters.offset??0,p_limit:filters.limit??24});
 if(error||!data)return null;return withAddresses(data as CatalogResult);
}
export async function publicProperty(id:string,purpose:string):Promise<CatalogDetail|null>{
 const client=publicClient();if(!client)return null;
 const {data,error}=await client.rpc("nucleo_public_property",{p_group:id,p_purpose:purpose});
 if(error||!data)return null;
 const property=data as CatalogDetail;
 const addresses=await publicAddresses(property.offers.slice(0,100).map(o=>({group_id:id,purpose,advertiser_id:o.id})));
 return {...property,offers:property.offers.map(o=>{const a=addresses.find(r=>r.requested_advertiser===o.id);return a?{...o,address:addressFields(a)}:o;})};
}
export async function publicRegions():Promise<CatalogRegion[]>{
 const client=publicClient();if(!client)return [];
 const {data,error}=await client.rpc("nucleo_public_regions");
 return error||!data?[]:data as CatalogRegion[];
}

// Keep reference locations available even when the inventory is empty.
export async function publicSearchRegions():Promise<CatalogRegion[]>{
 return searchLocationRegions(await publicRegions());
}

import {searchRpcArgs,type SearchIntent} from "./search-intent";
import type {FavoriteRef,CompareRow} from "./comparison";
export async function searchCatalog(intent:SearchIntent,page:number):Promise<CatalogResult|null>{
 const client=publicClient();if(!client)return null;
 const {data,error}=await client.rpc("nucleo_search_public",{p_slug:null,...searchRpcArgs(intent,page)});
 // During a rolling migration, retain the existing catalog only when no search criterion could be lost.
 if(error?.code==="PGRST202"&&!intent.empty&&!intent.categories.length&&!intent.locations.length&&intent.beds===null&&intent.parking===null&&intent.suites===null&&intent.area===null&&intent.maxPrice===null&&!intent.amenities.length)return publicCatalog({purpose:intent.purpose==="all"?null:intent.purpose,offset:(page-1)*24});
 return error||!data?null:withAddresses(data as CatalogResult);
}
export async function compareCatalog(refs:FavoriteRef[],slug:string|null):Promise<CompareRow[]|null>{
 const client=publicClient();if(!client)return null;
 const {data,error}=await client.rpc("nucleo_compare_public",{p_slug:slug,p_refs:refs});
 return error||!Array.isArray(data)?null:data as CompareRow[];
}

import type {ReputationSummary} from "./reputation";
export async function publicReputationSummaries(orgs:string[]):Promise<ReputationSummary[]|null>{
 const c=publicClient();if(!orgs.length)return [];if(!c)return null;
 const results:ReputationSummary[]=[];
 for(let i=0;i<orgs.length;i+=100){const r=await c.rpc("nucleo_reputation_summary",{p_orgs:orgs.slice(i,i+100)});if(r.error||!Array.isArray(r.data))return null;results.push(...r.data as ReputationSummary[]);}
 return results;
}

import {type MapBounds,type MapResult,type ViewportResult} from "./property-map";
export async function mapCatalog(intent:SearchIntent,b:MapBounds):Promise<MapResult|null>{
 const c=publicClient();if(!c)return null;
 const {p_page:_,...args}=searchRpcArgs(intent,1);
 const r=await c.rpc("nucleo_map_search",{...args,p_south:b.south,p_west:b.west,p_north:b.north,p_east:b.east});
 return r.error||!r.data?null:r.data as MapResult;
}

export async function mapViewport(intent:SearchIntent,b:MapBounds,page:number):Promise<ViewportResult|null>{
 const c=publicClient();if(!c)return null;
 const r=await c.rpc("nucleo_map_viewport",{...searchRpcArgs(intent,page),p_south:b.south,p_west:b.west,p_north:b.north,p_east:b.east});
 return r.error||!r.data?null:r.data as ViewportResult;
}

import type {DirectoryResult} from "./directory";
export async function publicDirectoryLogos(orgs:string[]):Promise<Record<string,string>>{
 const c=publicClient();if(!c||!orgs.length||orgs.length>24)return {};
 const {data,error}=await c.rpc("nucleo_directory_logos",{p_orgs:orgs});
 if(error||!Array.isArray(data))return {};
 return Object.fromEntries((data as {organization_id:string;logo_id:string}[]).map(r=>[r.organization_id,r.logo_id]));
}
export async function publicDirectory(kind:string,q:string,page:number):Promise<DirectoryResult|null>{
 const c=publicClient();if(!c)return null;const {data,error}=await c.rpc("nucleo_directory",{p_kind:kind,p_q:q,p_page:page});
 if(error||!data)return null;
 const result=data as DirectoryResult,logos=await publicDirectoryLogos(result.items.map(p=>p.id));
 return {...result,items:result.items.map(p=>({...p,logo_id:logos[p.id]??null}))};
}
export async function publicDirectoryPortfolio(org:string,page:number):Promise<CatalogResult|null>{
 const c=publicClient();if(!c)return null;const {data,error}=await c.rpc("nucleo_directory_portfolio",{p_org:org,p_page:page});
 return error||!data?null:withAddresses(data as CatalogResult);
}
