import {platformOrigin} from "./auth/config.ts";
import {publicIndexing} from "./public-release.ts";
import {categoryLabels} from "./panel.ts";
import type {CatalogDetail,CatalogRegion} from "./catalog.ts";

export const noIndex={index:false,follow:false} as const;
export function seoOrigin(){
 if(!publicIndexing())return null;
 const origin=platformOrigin();if(!origin)return null;
 const host=new URL(origin).hostname.toLowerCase();
 // An explicit production flag is necessary but cannot make a development host indexable.
 if(!host.includes(".")||/^[0-9.]+$/.test(host)||host.endsWith(".local")||host.endsWith(".localhost")||host.endsWith(".test")||host.endsWith(".example")||host.endsWith(".invalid"))return null;
 return origin;
}
export function publicPageRobots(eligible=true){return seoOrigin()&&eligible?{index:true,follow:true, "max-image-preview":"large" as const}:noIndex;}
export const propertyPath=(id:string,purpose:"sale"|"rent")=>"/imovel/"+id+"?purpose="+purpose;
export const canonical=(path:string)=>{const origin=seoOrigin();return origin?origin+path:undefined;};
export const slugify=(text:string)=>text.normalize("NFD").replace(/[\u0300-\u036f]/g,"").toLowerCase().replace(/[^a-z0-9]+/g,"-").replace(/^-|-$/g,"");
export const seoCategories={apartamentos:"apartment",casas:"house",sobrados:"townhouse",terrenos:"land",comerciais:"commercial",rurais:"rural"} as const;
type Category=keyof typeof seoCategories;
export const seoCities={curitiba:{city:"Curitiba",uf:"PR"}} as const;
type City=keyof typeof seoCities;
export type SeoLanding={purpose:"sale"|"rent";city:string;uf:string;neighborhood:string|null;category:Category|null;path:string;title:string;location:string;};
export function landing(purpose:"sale"|"rent",citySlug:string,filters:string[],regions:CatalogRegion[]):SeoLanding|null{
 if(!Object.hasOwn(seoCities,citySlug)||filters.length>2||filters.some(f=>!f||f.length>100||slugify(f)!==f))return null;
 const city=seoCities[citySlug as City];
 let category:Category|null=null,neighborhood:string|null=null;
 const parts=[...filters];
 const last=parts.at(-1);
 if(last&&Object.hasOwn(seoCategories,last)){category=parts.pop() as Category;}
 if(parts.length>1)return null;
 if(parts.length){
  const matches=[...new Set(regions.filter(r=>slugify(r.city)===citySlug&&r.uf===city.uf&&slugify(r.neighborhood)===parts[0]).map(r=>r.neighborhood))];
  if(matches.length!==1||Object.hasOwn(seoCategories,parts[0]))return null;
  neighborhood=matches[0];
 }
 const label=category?({apartamentos:"Apartamentos",casas:"Casas",sobrados:"Sobrados",terrenos:"Terrenos",comerciais:"Imóveis comerciais",rurais:"Imóveis rurais"}[category]):"Imóveis";
 const place=neighborhood?neighborhood+", "+city.city:city.city;
 return {purpose,city:city.city,uf:city.uf,neighborhood,category,path:"/"+(purpose==="sale"?"comprar":"alugar")+"/"+citySlug+(filters.length?"/"+filters.join("/"):""),title:label+(purpose==="sale"?" à venda em ":" para alugar em ")+place,location:[neighborhood,city.city,city.uf].filter(Boolean).join(", ")};
}
export function propertyTitle(p:CatalogDetail){
 const category=categoryLabels[p.category]??"Imóvel";
 const area=p.area? " · "+p.area+" m²":"";
 return category+(p.bedrooms&&p.bedrooms>0?" com "+p.bedrooms+" "+(p.bedrooms===1?"quarto":"quartos"):"")+(p.purpose==="sale"?" à venda":" para alugar")+" em "+(p.neighborhood?p.neighborhood+", ":"")+p.city+area;
}
export function propertyDescription(p:CatalogDetail){return propertyTitle(p)+". Confira fotos, características, valores e ofertas disponíveis no Núcleo.";}
export function validPage(value:unknown,max=416667){if(value===undefined)return 1;if(typeof value!=="string"||!/^\d{1,6}$/.test(value))return null;const n=Number(value);return n>=1&&n<=max&&String(n)===value?n:null;}
export function seoPagePath(path:string,page:number){return path+(page>1?"?page="+page:"");}
export function onlyPagination(params:Record<string,unknown>){return Object.keys(params).every(k=>k==="page"||k.startsWith("utm_")||["gclid","fbclid"].includes(k));}
export const xmlEscape=(s:string)=>s.replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&apos;"}[c]!));
export const xmlDoc=(root:string,body:string)=>'<?xml version="1.0" encoding="UTF-8"?>\n<'+root+' xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">'+body+'</'+root+'>';
export const sitemapUrl=(url:string)=>"<url><loc>"+xmlEscape(url)+"</loc></url>";
export const SITEMAP_BATCH=100;
export const SITEMAP_SHARD=1000;
export const sitemapCount=(total:number)=>Math.min(10000,Math.ceil(Math.max(0,total)/SITEMAP_SHARD));
