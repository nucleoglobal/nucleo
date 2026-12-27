import {categoryLabels} from "./panel.ts";
import {fold,mergeIntent,type SearchIntent} from "./search-intent.ts";
import type {CatalogRegion} from "./catalog.ts";
export type ExploreFilters={purpose:"all"|"sale"|"rent";query:string;location:string;category:string;beds:string;parking:string;suites:string;area:string;maxPrice:string};
const str=(value:unknown,max:number)=>typeof value==="string"?value.trim().slice(0,max):"";
const integer=(input:unknown,min:number,max:number)=>{const s=str(input,18);if(!/^(?:\d+|\d{1,3}(?:\.\d{3})+)$/.test(s))return "";const n=Number(s.replaceAll(".",""));return Number.isSafeInteger(n)&&n>=min&&n<=max?String(n):"";};
const count=(input:unknown)=>{const v=integer(input,1,100);return v?String(Math.min(3,Number(v))):"";};
export function readExploreFilters(params:Record<string,unknown>):ExploreFilters{
 const category=str(params.category,30);
 return {purpose:params.purpose==="sale"||params.purpose==="rent"?params.purpose:"all",query:str(params.q,400),location:str(params.location,100),category:Object.hasOwn(categoryLabels,category)?category:"",beds:count(params.beds),parking:count(params.parking),suites:count(params.suites),area:integer(params.area,1,1000000),maxPrice:integer(params.maxPrice,1,90071992547409)};
}
export function applyExploreFilters(intent:SearchIntent,filters:ExploreFilters,regions:CatalogRegion[]=[]):SearchIntent{
 // If the explicit selection is a city and the text specifies a neighborhood
 // in that city, keep the narrower scope, including city/UF to avoid homonyms.
 const cityRegions=regions.filter(r=>fold(r.city+", "+r.uf)===fold(filters.location));
 const narrower=cityRegions.length?cityRegions.filter(r=>intent.locations.some(l=>fold(l)===fold(r.neighborhood))).map(r=>r.neighborhood+", "+r.city+", "+r.uf):[];
 const i=mergeIntent(intent,{purpose:filters.purpose,category:filters.category,location:narrower.length?"":filters.location});
 if(narrower.length)i.locations=[...new Set(narrower)].slice(0,10);
 for(const field of ["beds","parking","suites","area"] as const)if(filters[field])i[field]=Math.max(i[field]??0,Number(filters[field]));
 if(filters.maxPrice)i.maxPrice=Math.min(i.maxPrice??Infinity,Number(filters.maxPrice)*100);
 // A deliberate structured filter remains useful even if accompanying free text is unrecognized.
 // Do not discard contradictions between recognized text/explicit filters.
 if(intent.empty&&(filters.location||filters.category||filters.beds||filters.parking||filters.suites||filters.area||filters.maxPrice||filters.purpose!=="all"))i.empty=false;
 return i;
}
export function exploreHref(f:ExploreFilters,page=1,flowToken?:string){
 const p=new URLSearchParams();
 for(const [key,value] of Object.entries(f)){if(value&&!(key==="purpose"&&value==="all"))p.set(key==="query"?"q":key,value);}
 if(page>1)p.set("page",String(page));
 if(flowToken)p.set("flow",flowToken);
 return "/explorar"+(p.size?"?"+p.toString():"");
}
