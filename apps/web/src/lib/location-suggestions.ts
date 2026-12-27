import {searchLocationRegions} from "./site-locations.ts";
import type {CatalogRegion} from "./catalog.ts";
export type LocationOption={value:string;label:string;detail:string};
const fold=(v:string)=>v.normalize("NFD").replace(/[\u0300-\u036f]/g,"").toLocaleLowerCase("pt-BR").trim();
export function portalLocationOptions(regions:readonly CatalogRegion[]):LocationOption[]{
 const options=new Map<string,LocationOption>();
 for(const {city,uf,neighborhood} of searchLocationRegions(regions)){
  const town=city+", "+uf;
  options.set(fold(town),{value:town,label:city,detail:uf});
  const value=neighborhood+", "+town;
  options.set(fold(value),{value,label:neighborhood,detail:town});
 }
 return [...options.values()].sort((a,b)=>a.label.localeCompare(b.label,"pt-BR")||a.detail.localeCompare(b.detail,"pt-BR"));
}
export function locationSuggestions(options:readonly LocationOption[],query:string,limit=50):LocationOption[]{
 const term=fold(query);if(!term)return [];
 const score=(o:LocationOption)=>{
  const label=fold(o.label),value=fold(o.value);
  if(label===term||value===term)return 0;
  if(label.startsWith(term))return 1;
  if(label.split(/\s+/).some(word=>word.startsWith(term)))return 2;
  if(label.includes(term))return 3;
  if(value.includes(term))return 4;
  return 5;
 };
 return options.map(o=>({o,rank:score(o)})).filter(x=>x.rank<5).sort((a,b)=>a.rank-b.rank||a.o.label.localeCompare(b.o.label,"pt-BR")||a.o.detail.localeCompare(b.o.detail,"pt-BR")).slice(0,limit).map(x=>x.o);
}
