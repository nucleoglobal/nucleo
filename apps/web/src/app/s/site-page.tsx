import {readFlowIntent} from "../../lib/flow-search-token";
import {parseSearchIntent,mergeIntent,type SearchIntent} from "../../lib/search-intent";
import {SiteGallery} from "../demonstracao/sites/site-gallery";
import {siteSearch,type SiteMeta,type SiteCatalog} from "../../lib/agency-sites";
import "./agency-live.css";
export type SearchParams={purpose?:string;category?:string;region?:string;q?:string;page?:string;flow?:string};
export async function AgencySitePage({meta,params,path,preview,load,portalOrigin=""}:{meta:SiteMeta;params:SearchParams;path:string;preview:boolean;portalOrigin?:string;load:(filters:SearchIntent,page:number)=>Promise<SiteCatalog|null>}){
 const {search}=siteSearch(params,meta);
 const interpreted=preview?null:readFlowIntent(params.flow,search.query,meta.config.slug);
 const intent=mergeIntent(interpreted??parseSearchIntent(search.query,meta.regions),{purpose:search.purpose,category:search.category,location:search.region});
 const catalog=await load(intent,Math.min(search.page,416667));
 if(!catalog)return <main className="agency-site-unavailable"><h1>Site temporariamente indisponível</h1><p>Tente novamente em alguns instantes.</p></main>;
 return <SiteGallery key={JSON.stringify(search)} initialModel={meta.config.model} site={{meta,catalog,search:{...search,flowToken:interpreted?params.flow:undefined},intent,path,preview,portalOrigin}}/>;
}
