import {demosEnabled} from "../../../lib/public-release";
import {canonical,publicPageRobots,noIndex,propertyPath,propertyTitle,propertyDescription} from "../../../lib/seo";
import {seoProperty} from "../../../lib/seo-server";
import type {Metadata} from "next";
import {notFound} from "next/navigation";
import {findDemoProperty,demoOffersFor} from "../../../lib/demo-offers";
import {JsonLd} from "../../seo-components/json-ld";
import {PropertyDetail} from "./property-detail";
import {LiveDetail} from "./live-detail";
import {publicReputationSummaries} from "../../../lib/catalog-server";
import {isUuid} from "../../../lib/panel";
type DetailProps={params:Promise<{id:string}>;searchParams:Promise<{purpose?:string;advertiser?:string}>};
export async function generateMetadata({params,searchParams}:DetailProps):Promise<Metadata>{
 const [{id},qp]=await Promise.all([params,searchParams]);
 if(!isUuid(id))return {title:"Imóvel | Núcleo",robots:noIndex};
 const purpose=qp.purpose==="rent"?"rent":"sale";
 const p=await seoProperty(id,purpose);if(!p)return {title:"Imóvel indisponível | Núcleo",robots:noIndex};
 const title=propertyTitle(p)+" | Núcleo",description=propertyDescription(p),url=canonical(propertyPath(id,purpose));
 return {title,description,robots:publicPageRobots(!qp.advertiser&&(qp.purpose===undefined||qp.purpose==="sale"||qp.purpose==="rent")),alternates:{canonical:url},openGraph:{title,description,url,siteName:"Núcleo",locale:"pt_BR",type:"website",images:p.cover_photo&&url?[{url:new URL("/api/public-photo/"+p.cover_photo,url).href,alt:propertyTitle(p)}]:undefined}};
}
export const dynamic="force-dynamic";
export default async function Page({params,searchParams}:{params:Promise<{id:string}>;searchParams:Promise<{purpose?:string;advertiser?:string}>}){
 const {id}=await params;
 const demo=demosEnabled()?findDemoProperty(id):null;
 if(demo)return <PropertyDetail property={demo} offers={demoOffersFor(demo)}/>;
 if(!isUuid(id))notFound();
 const qp=await searchParams;
 const purpose=qp.purpose==="rent"?"rent":"sale";
 const property=await seoProperty(id,purpose);if(!property)notFound();
 const reputation=await publicReputationSummaries(property.offers.map(o=>o.id));
 if(qp.advertiser){
  if(!isUuid(qp.advertiser))notFound();
  const offer=property.offers.find(o=>o.id===qp.advertiser);if(!offer)notFound();
  return <LiveDetail reputation={reputation} key={offer.id} property={{...property,offers:[offer],advertiser_count:1,price_cents:offer.price_cents,cover_photo:offer.photos?.[0]??null,bedrooms:offer.bedrooms??null,parking:offer.parking??null,area:offer.area??null}}/>;
 }
 const url=canonical(propertyPath(id,purpose));
 return <>{url&&<JsonLd data={{"@context":"https://schema.org","@type":"RealEstateListing",name:propertyTitle(property),description:propertyDescription(property),url, ...(property.cover_photo?{image:new URL("/api/public-photo/"+property.cover_photo,url).href}:{}),offers:property.offers.map(o=>({"@type":"Offer",price:o.price_cents/100,priceCurrency:"BRL",url:canonical(propertyPath(id,purpose)+"&advertiser="+o.id)}))}}/>}<LiveDetail reputation={reputation} property={property}/></>;
}
