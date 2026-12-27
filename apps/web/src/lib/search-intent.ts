import {categoryLabels} from "./panel.ts";
import type {CatalogRegion} from "./catalog.ts";
export const amenityLabels={pool:"piscina",balcony:"sacada",barbecue:"churrasqueira",gym:"academia",elevator:"elevador",furnished:"mobiliado",garden:"jardim",doorman:"portaria",playground:"playground",office:"escritório",suite:"suíte"} as const;
export type Amenity=keyof typeof amenityLabels;
export type SearchIntent={purpose:"all"|"sale"|"rent";categories:string[];locations:string[];beds:number|null;parking:number|null;suites:number|null;area:number|null;maxPrice:number|null;amenities:Amenity[];empty:boolean};
export const emptyIntent=():SearchIntent=>({purpose:"all",categories:[],locations:[],beds:null,parking:null,suites:null,area:null,maxPrice:null,amenities:[],empty:false});
export const fold=(v:string)=>v.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g,"").trim();
const escapeRx=(s:string)=>s.replace(/[.*+?^${}()|[\]\\]/g,"\\$&");
const contains=(q:string,t:string)=>new RegExp("(^|[^a-z0-9])"+escapeRx(fold(t))+"(?:s)?(?=$|[^a-z0-9])").test(q);
const words:Record<string,number>={um:1,uma:1,dois:2,duas:2,tres:3,quatro:4,cinco:5,seis:6,sete:7,oito:8,nove:9,dez:10};
export function parseSearchIntent(query:string,regions:CatalogRegion[]|string[]=[]):SearchIntent{
 const q=fold(query).slice(0,400),i=emptyIntent();
 const aliases:Record<string,string[]>={apartment:["apartamento","apto","apartamentos"],house:["casa","casas"],townhouse:["sobrado","sobrados"],land:["terreno","lote"],commercial:["comercial","sala comercial","loja"],rural:["chacara","sitio","fazenda"],other:[]};
 i.categories=Object.entries(aliases).filter(([,terms])=>terms.some(t=>contains(q,t))).map(([k])=>k);
 const options=regions.flatMap(r=>typeof r==="string"?[r]:[r.neighborhood,r.city].filter(Boolean));
 // Prefer longer recognized locations; don't also treat parts of a neighborhood as distinct preferences.
 const locations=[...new Set(options)].sort((a,b)=>b.length-a.length);
 const selected:string[]=[];for(const loc of locations){if(selected.length<10&&contains(q,loc)&&!selected.some(x=>fold(x).includes(fold(loc))))selected.push(loc);}
 // A city qualifies the named neighborhood, rather than widening it to the whole city.
 const cityNames=regions.flatMap(r=>typeof r==="string"?[]:[r.city]);
 const neighborhoods=selected.filter(l=>!cityNames.some(c=>fold(c)===fold(l)));
 i.locations=neighborhoods.length&&!/\bou\b/.test(q)?neighborhoods:selected;
 if(!i.locations.length){
  const loc=query.match(/\b(?:no|na|em)\s+(.+?)(?=\s+(?:com|até|ate|para|de\s+\d|que|e\s+com|por)\b|[;.!?]|$)/i)?.[1]?.trim();
  if(loc&&loc.length<=100&&!/^(condom[ií]nio|pr[eé]dio|bom estado|construç[aã]o)$/i.test(loc))i.locations=[loc];
 }
 const rent=/\b(alugar|aluguel|locacao|locar)\b/.test(q),sale=/\b(comprar|compra|venda)\b/.test(q);
 if(rent!==sale)i.purpose=rent?"rent":"sale";
 const count=(term:string)=>{const v=q.match(new RegExp("\\b(\\d+|"+Object.keys(words).join("|")+")\\s+(?:"+term+")\\b"))?.[1];if(!v)return null;const n=words[v]??Number(v);return Number.isSafeInteger(n)&&n>=0&&n<=100?n:null;};
 i.beds=count("quartos?|dormitorios?");i.parking=count("vagas?");i.suites=count("suites?");
 const area=q.match(/(?:minimo(?: de)?|a partir de|mais de|com)?\s*\b(\d{1,5})\s*(?:m²|m2|metros quadrados)(?=$|[^a-z0-9])/);if(area){const n=Number(area[1]);if(n>0)i.area=n;}
 const budget=q.match(/(?:ate|maximo(?: de)?|orcamento(?: de)?)\s*(?:r\$\s*)?(\d[\d.,]*)(?:\s*(milhoes|milhao|mil))?/);
 if(budget){const amount=Number(budget[1].replace(/\./g,"").replace(",","."))*(budget[2]==="mil"?1000:budget[2]?1000000:1)*100;if(Number.isSafeInteger(Math.round(amount))&&amount>0)i.maxPrice=Math.round(amount);}
 i.amenities=(Object.keys(amenityLabels) as Amenity[]).filter(k=>{const term=fold(amenityLabels[k]);return contains(q,term)&&!new RegExp("\\b(?:sem|nao quero)\\s+"+escapeRx(term)+"\\b").test(q);});
 if(i.suites!==null)i.amenities=i.amenities.filter(a=>a!=="suite");
 i.empty=!!q&&!intentLabels(i).length;return i;
}
export function validateIntent(x:unknown):x is SearchIntent{
 if(!x||typeof x!=="object")return false;const i=x as SearchIntent;
 return Object.keys(i).sort().join(",")==="amenities,area,beds,categories,empty,locations,maxPrice,parking,purpose,suites"&&["all","sale","rent"].includes(i.purpose)&&Array.isArray(i.categories)&&i.categories.length<=7&&i.categories.every(c=>typeof c==="string"&&Object.hasOwn(categoryLabels,c))&&Array.isArray(i.locations)&&i.locations.length<=10&&i.locations.every(l=>typeof l==="string"&&l.trim().length>0&&l.length<=100&&!/[\u0000-\u001f\u007f]/.test(l))&&Array.isArray(i.amenities)&&i.amenities.length<=Object.keys(amenityLabels).length&&i.amenities.every(a=>Object.hasOwn(amenityLabels,a))&&[i.beds,i.parking,i.suites].every(n=>n===null||Number.isInteger(n)&&n>=0&&n<=100)&&(i.area===null||Number.isInteger(i.area)&&i.area>0&&i.area<=1000000)&&(i.maxPrice===null||Number.isSafeInteger(i.maxPrice)&&i.maxPrice>0)&&typeof i.empty==="boolean";
}
export function intentLabels(i:SearchIntent){return [i.purpose==="sale"?"Compra":i.purpose==="rent"?"Locação":null,...i.categories.map(c=>categoryLabels[c as keyof typeof categoryLabels]),...i.locations,i.beds!==null?i.beds+"+ quartos":null,i.parking!==null?i.parking+"+ vagas":null,i.suites!==null?i.suites+"+ suítes":null,i.area!==null?i.area+"+ m²":null,i.maxPrice!==null?"Até "+(i.maxPrice/100).toLocaleString("pt-BR",{style:"currency",currency:"BRL",maximumFractionDigits:0}):null,...i.amenities.map(a=>amenityLabels[a])].filter((x):x is string=>!!x);}
export function mergeIntent(i:SearchIntent,explicit:{purpose?:string;category?:string;location?:string}):SearchIntent{
 const out={...i,categories:[...i.categories],locations:[...i.locations],amenities:[...i.amenities]};
 if(explicit.purpose==="sale"||explicit.purpose==="rent"){if(out.purpose!=="all"&&out.purpose!==explicit.purpose)out.empty=true;out.purpose=explicit.purpose;}
 if(explicit.category&&explicit.category!=="all"&&Object.hasOwn(categoryLabels,explicit.category)){if(out.categories.length&&!out.categories.includes(explicit.category))out.empty=true;out.categories=[explicit.category];}
 if(explicit.location&&explicit.location!=="all"){const loc=explicit.location.trim().slice(0,100);if(out.locations.length&&!out.locations.some(l=>fold(l)===fold(loc)||fold(l).includes(fold(loc))||fold(loc).includes(fold(l))))out.empty=true;out.locations=loc?[loc]:out.locations;}
 return out;
}
export function readIntent(raw:string|undefined):SearchIntent|null{if(!raw||raw.length>3500)return null;try{const value=JSON.parse(raw);return validateIntent(value)?value:null;}catch{return null;}}
export function searchRpcArgs(i:SearchIntent,page:number){return {p_purpose:i.purpose,p_categories:i.categories,p_locations:i.locations,p_beds:i.beds,p_parking:i.parking,p_suites:i.suites,p_area:i.area,p_price:i.maxPrice,p_amenities:i.amenities,p_empty:i.empty,p_page:page};}
