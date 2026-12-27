import {categoryLabels} from "./panel.ts";
export type PublicAddress={street:string;street_number:string;postal_code:string|null;neighborhood:string;city:string;uf:string};
export function formatPublicAddress(a:PublicAddress){return [a.street+", "+a.street_number,a.neighborhood,a.city+"/"+a.uf,a.postal_code?"CEP "+a.postal_code.replace(/^(\d{5})(\d{3})$/,"$1-$2"):null].filter(Boolean).join(" · ");}
export type CatalogProperty={address?:PublicAddress;id:string;purpose:"sale"|"rent";category:keyof typeof categoryLabels;neighborhood:string;city:string;uf:string;bedrooms:number|null;parking:number|null;area:number|null;price_cents:number;advertiser_count:number;released_at:string;cover_photo?:string|null;matched_offer_id?:string;mentions?:string[];title?:string|null;suites?:number|null};
export type CatalogOffer={address?:PublicAddress;id:string;name:string;price_cents:number;title?:string;description?:string;features?:string;condo_amenities?:string[];condo_other?:string;suites?:number|null;bathrooms?:number|null;total_area_m2?:number|null;condo_cents?:number|null;iptu_annual_cents?:number|null;furnishing?:string|null;condition?:string|null;occupancy?:string|null;photos?:string[];bedrooms?:number|null;parking?:number|null;area?:number|null};
export type CatalogDetail=CatalogProperty&{offers:CatalogOffer[]};
export type CatalogResult={total:number;items:CatalogProperty[]};
export type CatalogRegion={city:string;neighborhood:string;uf:string};
export type CatalogFilters={purpose:"sale"|"rent"|null;category:keyof typeof categoryLabels|null;location:string|null;bedrooms:number|null;parking:number|null;price:number|null;offset:number;limit:number};
const normalized=(s:string)=>s.normalize("NFD").replace(/[\u0300-\u036f]/g,"").toLowerCase();
const words:Record<string,number>={um:1,uma:1,dois:2,duas:2,tres:3,quatro:4,cinco:5};
export function parseCatalogQuery(query:string){
 const q=normalized(query),category=Object.entries(categoryLabels).find(([,label])=>new RegExp("\\b"+normalized(label)+"s?\\b").test(q))?.[0] as CatalogFilters["category"]??null;
 const count=(regex:RegExp)=>{const value=q.match(regex)?.[1];if(!value)return null;const n=words[value]??Number(value);return Number.isInteger(n)&&n>=0&&n<=100?n:null;};
 const bedrooms=count(/\b(\d+|um|uma|dois|duas|tres|quatro|cinco)\s+(?:quartos?|dormitorios?)/),parking=count(/\b(\d+|um|uma|dois|duas|tres|quatro|cinco)\s+vagas?/);
 const match=q.match(/(?:ate|maximo(?: de)?|orcamento(?: de)?)\s*(?:r\$\s*)?(\d[\d.,]*)(?:\s*(milhoes|milhao|mil))?/);
 let price:number|null=null;
 if(match){const amount=Number(match[1].replace(/\./g,"").replace(",","."))*(match[2]==="mil"?1000:match[2]?1000000:1)*100;if(Number.isSafeInteger(Math.round(amount))&&amount>0)price=Math.round(amount);}
 const locationMatch=query.match(/\b(?:no|na|em)\s+(.+?)(?:\s+(?:até|ate|com|de\s+\d|para|que|maximo|máximo)\b|[;.!?]|$)/i);
 const location=locationMatch?.[1]?.trim().slice(0,200)||null;
 return {category,bedrooms,parking,price,location};
}
export function catalogHref(filters:{purpose?:string;query?:string;location?:string;page?:number}){
 const p=new URLSearchParams();if(filters.purpose&&filters.purpose!=="all")p.set("purpose",filters.purpose);if(filters.query)p.set("q",filters.query);if(filters.location)p.set("location",filters.location);if(filters.page&&filters.page>1)p.set("page",String(filters.page));
 return "/explorar"+(p.size?"?"+p.toString():"");
}
