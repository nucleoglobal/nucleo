import {mapStyle} from "../../lib/map-config";
import {canonical,publicPageRobots,onlyPagination,validPage,seoPagePath} from "../../lib/seo";
import type {Metadata} from "next";
import {searchCatalog,publicSearchRegions} from "../../lib/catalog-server";
import {parseSearchIntent} from "../../lib/search-intent";
import {applyExploreFilters,readExploreFilters} from "../../lib/explore-filters";
import {readFlowIntent} from "../../lib/flow-search-token";
import {LiveExplore} from "./live-explore";
export const dynamic="force-dynamic";
export async function generateMetadata({searchParams}:{searchParams:Promise<Record<string,string|string[]|undefined>>}):Promise<Metadata>{const params=await searchParams,page=validPage(params.page);return {title:"Explorar imóveis | Núcleo",description:"Explore imóveis publicados e compare ofertas de imobiliárias.",robots:publicPageRobots(onlyPagination(params)&&page===1),alternates:{canonical:onlyPagination(params)&&page?canonical(seoPagePath("/explorar",page)):undefined}};}
export default async function Page({searchParams}:{searchParams:Promise<Record<string,string|string[]|undefined>>}){
 const params=await searchParams,filters=readExploreFilters(params);
 const p=Number(params.page??"1"),page=Number.isSafeInteger(p)&&p>0&&p<=416667?p:1;
 const regions=await publicSearchRegions(),interpreted=readFlowIntent(params.flow,filters.query,"portal");
 const intent=applyExploreFilters(interpreted??parseSearchIntent(filters.query,regions),filters,regions);
 const result=await searchCatalog(intent,page);
 return <LiveExplore key={JSON.stringify(filters)} mapStyleUrl={mapStyle()} initialMap={params.view!=="list"} result={result} regions={regions} filters={filters} page={page} intent={intent} flowToken={interpreted&&typeof params.flow==="string"?params.flow:undefined}/>;
}
