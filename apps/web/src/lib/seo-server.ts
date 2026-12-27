import {cache} from "react";
import {publicProperty,publicRegions,searchCatalog} from "./catalog-server";
import {emptyIntent} from "./search-intent";
import {landing,seoCategories,slugify,type SeoLanding} from "./seo";
import type {CatalogProperty,CatalogRegion} from "./catalog";

export const seoRegions=cache(publicRegions);
export const seoProperty=cache(publicProperty);
export const seoLanding=cache(async(purpose:"sale"|"rent",city:string,filterKey:string,page:number)=>{
 const regions=await seoRegions();
 const scope=landing(purpose,city,filterKey?filterKey.split("/"):[],regions);
 if(!scope)return null;
 const intent={...emptyIntent(),purpose,locations:[scope.location],categories:scope.category?[seoCategories[scope.category]]:[]};
 const result=await searchCatalog(intent,page);
 const items=result?.items.filter(p=>matches(p,scope))??[];
 return {scope,regions,result,items};
});
function matches(p:CatalogProperty,scope:SeoLanding){return slugify(p.city)===slugify(scope.city)&&p.uf===scope.uf&&(!scope.neighborhood||slugify(p.neighborhood)===slugify(scope.neighborhood));}
export function relatedLandings(scope:SeoLanding,regions:CatalogRegion[],items:CatalogProperty[]){
 const city=slugify(scope.city), links=new Map<string,string>();
 function add(filters:string[]){
  const target=landing(scope.purpose,city,filters,regions);if(target&&target.path!==scope.path)links.set(target.path,target.title);
 }
 add([]);
 for(const p of items){
  const neighborhood=slugify(p.neighborhood);
  const category=Object.entries(seoCategories).find(([,v])=>v===p.category)?.[0];
  if(neighborhood){add([neighborhood]);if(category)add([neighborhood,category]);}
  if(category)add([category]);
 }
 return [...links].slice(0,24);
}
