import {validInstitutional,type SiteInstitutional} from "./site-institutional.ts";
import {siteLocation} from "./site-locations.ts";
import {categoryLabels} from "./panel.ts";
import {parseSiteDemoQuery} from "./site-demo-search.ts";
export const siteModels={
 panorama:{name:"Panorama",description:"Modelo principal",layout:"Capa panorâmica com busca lateral",title:"Seu próximo endereço começa aqui.",subtitle:"Encontre imóveis que combinam com o seu momento."},
 signature:{name:"Signature",description:"Alto padrão",layout:"Imagem lateral e busca horizontal",title:"Imóveis que vão além do extraordinário.",subtitle:"Uma curadoria de residências exclusivas e endereços excepcionais."},
 essence:{name:"Essence",description:"Residencial elegante",layout:"Fotografia panorâmica com busca central",title:"O endereço de uma nova história.",subtitle:"Encontre um lugar que combina com a vida que você quer viver."},
 urban:{name:"Urban",description:"Carteiras amplas",layout:"Pesquisa primeiro, fotografias abaixo",title:"Sua cidade. Seu próximo endereço.",subtitle:"Explore os bairros e encontre imóveis do seu jeito."},
 elevate:{name:"Elevate",description:"Lançamentos",layout:"Capa editorial e vitrine de empreendimentos",title:"O futuro tem um novo endereço.",subtitle:"Arquitetura contemporânea, espaços que inspiram e uma nova perspectiva de morar."},
 living:{name:"Living",description:"Vendas e locações",layout:"Busca lateral e fotografia em destaque",title:"Mais do que uma casa, o seu lugar.",subtitle:"Encontre o espaço perfeito para os seus próximos capítulos."}
} as const;
export type SiteModel=keyof typeof siteModels;
export type SiteHeader="theme"|"light"|"dark";
export type SiteConfig={slug:string;model:SiteModel;brand:string;title:string;subtitle:string;accent:string;header?:SiteHeader;institutional?:SiteInstitutional};
export type SiteSnapshot={draft:SiteConfig|null;published:SiteConfig|null;revision:number;can_publish:boolean;inventory_count:number;published_at:string|null;reserved_slug:string|null;draft_cover_id?:string|null;published_cover_id?:string|null;draft_logo_id?:string|null;published_logo_id?:string|null;draft_video_id?:string|null;published_video_id?:string|null};
export type SiteMeta={organization_id:string;config:SiteConfig;regions:string[];categories:string[];hero_photo:string|null;cover_id?:string|null;logo_id?:string|null;video_id?:string|null};
export type SiteOffer={id:string;title:string;category:string;purpose:"sale"|"rent";price_cents:number;neighborhood:string|null;city:string|null;bedrooms:number|null;parking:number|null;area_m2:number|null;description:string|null;photo_id:string|null};
export type SiteCatalog={total:number;items:SiteOffer[]};
const reserved=new Set(["admin","api","painel","nucleo","www","control","login","preview"]);
export function siteSlug(name:string){return name.normalize("NFD").replace(/[\u0300-\u036f]/g,"").toLowerCase().replace(/[^a-z0-9]+/g,"-").replace(/^-+|-+$/g,"").slice(0,63).replace(/-+$/g,"");}
export function validSiteSlug(slug:unknown):slug is string{return typeof slug==="string"&&/^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$/.test(slug)&&!slug.includes("--")&&!reserved.has(slug);}
export function validSiteConfig(x:unknown):x is SiteConfig{
 if(!x||typeof x!=="object")return false;
 const v=x as SiteConfig;const keys=Object.keys(v);return keys.every(k=>["accent","brand","model","slug","subtitle","title","header","institutional"].includes(k))&&(!Object.hasOwn(v,"header")||v.header==="theme"||v.header==="light"||v.header==="dark")&&(!Object.hasOwn(v,"institutional")||validInstitutional(v.institutional))&&validSiteSlug(v.slug)&&typeof v.model==="string"&&Object.hasOwn(siteModels,v.model)&&[[v.brand,2,80],[v.title,3,120],[v.subtitle,3,240]].every(([s,min,max])=>typeof s==="string"&&s.trim().length>=Number(min)&&s.trim().length<=Number(max)&&!/[\u0000-\u001f\u007f]/.test(s))&&typeof v.accent==="string"&&(v.accent===""||/^#[0-9a-fA-F]{6}$/.test(v.accent));
}
export function defaultSite(name:string):SiteConfig{return {slug:siteSlug(name),model:"panorama",brand:name.slice(0,80),title:siteModels.panorama.title,subtitle:siteModels.panorama.subtitle,accent:""};}
export function accentText(hex:string){
 const [r,g,b]=[1,3,5].map(i=>{const c=parseInt(hex.slice(i,i+2),16)/255;return c<=.04045?c/12.92:((c+.055)/1.055)**2.4;});
 return (.2126*r+.7152*g+.0722*b)>.179?"#111111":"#ffffff";
}
export type SiteSearch={purpose:string;category:string;region:string;query:string;page:number;flowToken?:string};
export function siteSearch(params:Record<string,string|undefined>,meta:SiteMeta){
 const purpose=params.purpose==="sale"||params.purpose==="rent"?params.purpose:"all";
 const category=typeof params.category==="string"&&Object.hasOwn(categoryLabels,params.category)?params.category:"all";
 const region=siteLocation(params.region);
 const query=(typeof params.q==="string"?params.q:"").slice(0,300);
 const page=typeof params.page==="string"&&/^\d{1,6}$/.test(params.page)?Math.max(1,Number(params.page)):1;
 const parsed=parseSiteDemoQuery(query,meta.regions);
 const categoryKey=Object.entries(categoryLabels).find(([,label])=>label===parsed.category)?.[0];
 const empty=Boolean(query.trim()&&!parsed.features.length)||(purpose!=="all"&&!!parsed.purpose&&purpose!==parsed.purpose)||(category!=="all"&&!!categoryKey&&category!==categoryKey)||(region!=="all"&&!!parsed.region&&region!==parsed.region)||(parsed.beds!==undefined&&parsed.beds>999)||(parsed.parking!==undefined&&parsed.parking>999)||(parsed.maxPrice!==undefined&&parsed.maxPrice*100>999999999999999);
 return {search:{purpose,category,region,query,page},parsed,filters:{empty,purpose:purpose==="all"?parsed.purpose??"":purpose,category:category==="all"?categoryKey??"":category,region:region==="all"?parsed.region??"":region,beds:parsed.beds,parking:parsed.parking,max_price_cents:parsed.maxPrice===undefined?undefined:Math.floor(parsed.maxPrice*100)}};
}
export function siteQueryHref(path:string,search:SiteSearch){const p=new URLSearchParams();if(search.purpose!=="all")p.set("purpose",search.purpose);if(search.category!=="all")p.set("category",search.category);if(search.region!=="all")p.set("region",search.region);if(search.query)p.set("q",search.query);if(search.page>1)p.set("page",String(search.page));if(search.flowToken)p.set("flow",search.flowToken);return path+(p.size?"?"+p.toString():"")+"#demo-catalog";}

// Model structure stays independent from brand colour. A selected colour
// drives every semantic surface and a separately legible foreground.
const originalPalettes={
 panorama:{bg:"#f5f6f5",ink:"#172721",muted:"#53635d",accent:"#24594b",onaccent:"#ffffff",line:"#d6dedb",panel:"#ffffff",field:"#f5f7f6",hero:"#e5ebe8"},
 signature:{bg:"#101713",ink:"#f4f4eb",muted:"#abb9ac",accent:"#d2edb5",onaccent:"#192419",line:"#304239",panel:"#1c2821",field:"#152019",hero:"#17251d"},
 essence:{bg:"#f6f6f1",ink:"#20382e",muted:"#68786e",accent:"#23584a",onaccent:"#ffffff",line:"#d6dfd7",panel:"#ffffff",field:"#f3f6f1",hero:"#e7ede3"},
 urban:{bg:"#0d1527",ink:"#f5f7ff",muted:"#a8b7d2",accent:"#acc1ff",onaccent:"#101b39",line:"#344563",panel:"#1a2841",field:"#101c31",hero:"#14213a"},
 elevate:{bg:"#191d1d",ink:"#f6f3ec",muted:"#b5bdb4",accent:"#e8cc97",onaccent:"#252018",line:"#404946",panel:"#242e2a",field:"#1a2420",hero:"#25322d"},
 living:{bg:"#fffbf6",ink:"#493932",muted:"#827165",accent:"#a14e3d",onaccent:"#ffffff",line:"#e4d5c9",panel:"#fffdf9",field:"#f8f0e7",hero:"#f1e5d6"}
};
export function mixSiteColor(a:string,b:string,weight:number){
 return "#"+[1,3,5].map(i=>Math.round(parseInt(a.slice(i,i+2),16)*(1-weight)+parseInt(b.slice(i,i+2),16)*weight).toString(16).padStart(2,"0")).join("");
}
function luminance(hex:string){const [r,g,b]=[1,3,5].map(i=>{const c=parseInt(hex.slice(i,i+2),16)/255;return c<=.04045?c/12.92:((c+.055)/1.055)**2.4;});return .2126*r+.7152*g+.0722*b;}
export function siteContrast(a:string,b:string){const x=luminance(a),y=luminance(b);return (Math.max(x,y)+.05)/(Math.min(x,y)+.05);}
export function sitePalette(model:SiteModel,accent:string){
 const base=originalPalettes[model];
 if(!/^#[0-9a-fA-F]{6}$/.test(accent))return {...base,accentInk:base.accent};
 const dark=model==="signature"||model==="urban"||model==="elevate";
 const tint=(neutral:string,weight:number)=>mixSiteColor(neutral,accent,weight);
 const bg=tint(dark?"#101114":"#ffffff",dark?.17:.055),panel=tint(dark?"#202126":"#ffffff",dark?.24:.035),field=tint(dark?"#15161a":"#ffffff",dark?.21:.09),hero=tint(dark?"#202124":"#ffffff",dark?.34:.18);
 const line=tint(dark?"#54565d":"#c6c8cc",.25);
 const foreground=dark?"#ffffff":"#000000";
 const legible=(color:string)=>{for(let i=0;i<24&&[bg,panel,field,hero].some(surface=>siteContrast(color,surface)<4.5);i++)color=mixSiteColor(color,foreground,.2);return color;};
 const ink=legible(tint(dark?"#ffffff":"#111216",.07)),muted=legible(tint(dark?"#d0d1d4":"#42454c",.14));
 const onaccent=siteContrast(accent,"#ffffff")>=4.5?"#ffffff":"#000000";
 const accentInk=legible(accent);
 return {bg,panel,field,hero,ink,muted,line,accent:accent.toLowerCase(),onaccent,accentInk};
}
export function siteThemeVars(model:SiteModel,accent:string){
 const {accentInk,...palette}=sitePalette(model,accent);
 return Object.fromEntries([...Object.entries(palette).map(([k,v])=>["--site-"+k,v]),["--site-accent-ink",accentInk]]);
}
