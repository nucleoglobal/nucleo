import { demoProperties, type DemoProperty } from "./demo-search.ts";

export type DemoOffer = {
  id: string; name: string; initial: string; color: string;
  price: number; rating: number; reviewCount: number;
};
export type OfferSort = "reputation" | "price" | "reviews";

const advertisers = [
  {name:"Imobiliária Demo A",initial:"A",color:"forest",rating:4.9,reviewCount:128},
  {name:"Imobiliária Demo B",initial:"B",color:"slate",rating:4.7,reviewCount:84},
  {name:"Imobiliária Demo C",initial:"C",color:"violet",rating:4.8,reviewCount:36},
] as const;

export function findDemoProperty(id:string) {
  return demoProperties.find(property=>property.id===id);
}

export function demoOffersFor(property:DemoProperty):DemoOffer[] {
  return advertisers.slice(0,property.advertiserCount).map((advertiser,index)=>({
    ...advertiser,
    id:`${property.id}-${index+1}`,
    price:property.price+index*(property.purpose==="rent"?150:15000),
  }));
}

// Prototype only: a small prior tempers extreme ratings from tiny samples.
// The production score will use verified reviews, recency and documented methodology.
export function demoReputationScore(offer:DemoOffer) {
  const priorCount=20, priorMean=4.0;
  return (offer.rating*offer.reviewCount+priorMean*priorCount)/(offer.reviewCount+priorCount);
}

export function sortDemoOffers(offers:readonly DemoOffer[], order:OfferSort):DemoOffer[] {
  const copy=[...offers];
  if(order==="price")return copy.sort((a,b)=>a.price-b.price||a.id.localeCompare(b.id));
  if(order==="reviews")return copy.sort((a,b)=>b.reviewCount-a.reviewCount||a.id.localeCompare(b.id));
  return copy.sort((a,b)=>demoReputationScore(b)-demoReputationScore(a)||a.id.localeCompare(b.id));
}
