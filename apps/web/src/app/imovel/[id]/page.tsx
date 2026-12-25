import {notFound} from "next/navigation";
import {findDemoProperty,demoOffersFor} from "../../../lib/demo-offers";
import {PropertyDetail} from "./property-detail";
import {LiveDetail} from "./live-detail";
import {publicProperty} from "../../../lib/catalog-server";
import {isUuid} from "../../../lib/panel";
export const dynamic="force-dynamic";
export default async function Page({params,searchParams}:{params:Promise<{id:string}>;searchParams:Promise<{purpose?:string}>}){
 const {id}=await params;
 const demo=findDemoProperty(id);
 if(demo)return <PropertyDetail property={demo} offers={demoOffersFor(demo)}/>;
 if(!isUuid(id))notFound();
 const qp=await searchParams;
 const purpose=qp.purpose==="rent"?"rent":"sale";
 const property=await publicProperty(id,purpose);if(!property)notFound();
 return <LiveDetail property={property}/>;
}
