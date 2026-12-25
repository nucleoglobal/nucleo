import { notFound } from "next/navigation";
import { demoProperties } from "../../../lib/demo-search";
import { findDemoProperty, demoOffersFor } from "../../../lib/demo-offers";
import { PropertyDetail } from "./property-detail";

export function generateStaticParams() {
  return demoProperties.map(property=>({id:property.id}));
}
export const dynamicParams = false;

export default async function PropertyPage({params}:{params:Promise<{id:string}>}) {
  const {id}=await params;
  const property=findDemoProperty(id);
  if(!property)notFound();
  return <PropertyDetail property={property} offers={demoOffersFor(property)}/>;
}
