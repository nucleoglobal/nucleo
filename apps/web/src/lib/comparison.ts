import {amenityLabels,fold,type SearchIntent,type Amenity} from "./search-intent.ts";
export type FavoriteRef={id:string;purpose:"sale"|"rent"};
export type CompareRow=FavoriteRef&{category:string;title:string;neighborhood:string;city:string;uf:string;price_cents:number;bedrooms:number|null;parking:number|null;suites:number|null;area:number|null;condo_cents:number|null;iptu_annual_cents:number|null;advertiser_id:string;advertiser_name:string;mentions:Amenity[];photo_id:string|null};
export const refKey=(r:FavoriteRef)=>r.id+":"+r.purpose;
export function validRef(x:unknown):x is FavoriteRef{if(!x||typeof x!=="object")return false;const r=x as FavoriteRef;return typeof r.id==="string"&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/.test(r.id)&&["sale","rent"].includes(r.purpose);}
export function parseRefs(raw:string){try{const xs:unknown=JSON.parse(raw);if(!Array.isArray(xs))return [];return [...new Map(xs.filter(validRef).map(x=>[refKey(x),{id:x.id,purpose:x.purpose}])).values()];}catch{return [];}}
type Check={label:string;status:"match"|"miss"|"unknown"};
export function compareRows(rows:CompareRow[],intent:SearchIntent){
 const mixed=new Set(rows.map(r=>r.purpose)).size>1&&intent.purpose==="all";
 return rows.map(row=>{
 const checks:Check[]=[];function add(label:string,v:boolean|null){checks.push({label,status:v===null?"unknown":v?"match":"miss"});}
 if(intent.purpose!=="all")add("Finalidade",row.purpose===intent.purpose);
 if(intent.categories.length)add("Tipo de imóvel",intent.categories.includes(row.category));
 if(intent.locations.length)add("Localização",intent.locations.some(l=>fold([row.neighborhood,row.city,row.uf].join(", ")).includes(fold(l))));
 if(intent.maxPrice!==null&&!mixed)add("Orçamento",row.price_cents==null?null:row.price_cents<=intent.maxPrice);
 for(const [label,value,min] of [["Quartos",row.bedrooms,intent.beds],["Vagas",row.parking,intent.parking],["Suítes",row.suites,intent.suites],["Área",row.area,intent.area]] as [string,number|null,number|null][])if(min!==null)add(label,value===null?null:value>=min);
 for(const a of intent.amenities)add(amenityLabels[a],row.mentions.includes(a)?true:null);
 const match=checks.filter(c=>c.status==="match").length;
 return {row,checks,match,total:checks.length};
 }).sort((a,b)=>b.match-a.match||refKey(a.row).localeCompare(refKey(b.row)));
}
