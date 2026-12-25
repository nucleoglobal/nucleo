import {createClient} from "@supabase/supabase-js";
import {authConfig} from "./auth/config";
import {type CatalogDetail,type CatalogFilters,type CatalogResult,type CatalogRegion} from "./catalog";
function publicClient(){
 const config=authConfig();if(!config)return null;
 return createClient(config.url,config.key,{auth:{persistSession:false,autoRefreshToken:false,detectSessionInUrl:false},global:{fetch:(input,init)=>fetch(input,{...init,cache:"no-store"})}});
}
export async function publicCatalog(filters:Partial<CatalogFilters>={}):Promise<CatalogResult|null>{
 const client=publicClient();if(!client)return null;
 const {data,error}=await client.rpc("nucleo_public_catalog",{p_purpose:filters.purpose??null,p_category:filters.category??null,p_location:filters.location??null,p_min_bedrooms:filters.bedrooms??null,p_min_parking:filters.parking??null,p_max_price:filters.price??null,p_offset:filters.offset??0,p_limit:filters.limit??24});
 if(error||!data)return null;return data as CatalogResult;
}
export async function publicProperty(id:string,purpose:string):Promise<CatalogDetail|null>{
 const client=publicClient();if(!client)return null;
 const {data,error}=await client.rpc("nucleo_public_property",{p_group:id,p_purpose:purpose});
 return error||!data?null:data as CatalogDetail;
}
export async function publicRegions():Promise<CatalogRegion[]>{
 const client=publicClient();if(!client)return [];
 const {data,error}=await client.rpc("nucleo_public_regions");
 return error||!data?[]:data as CatalogRegion[];
}
