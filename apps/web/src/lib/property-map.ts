import type {CatalogProperty} from "./catalog.ts";
export type MapPosition={latitude:number;longitude:number};
export type MapBounds={south:number;west:number;north:number;east:number};
export type MappedProperty=CatalogProperty&MapPosition&{approximate?:boolean};
export type MapCluster=MapPosition&MapBounds&{count:number;price_cents:number;approximate:boolean;id:string|null;purpose:"sale"|"rent"|null;matched_offer_id:string|null};
export type ViewportResult={total:number;items:MappedProperty[];clusters:MapCluster[]};
export type MapResult={total:number;items:MappedProperty[]};
export const curitiba:MapPosition={latitude:-25.4284,longitude:-49.2733};
export function validPosition(v:unknown):v is MapPosition{
 if(!v||typeof v!=="object")return false;const p=v as MapPosition;
 return Number.isFinite(p.latitude)&&Number.isFinite(p.longitude)&&p.latitude>=-34&&p.latitude<=6&&p.longitude>=-74&&p.longitude<=-28;
}
export function approximatePosition(p:MapPosition):MapPosition{return {latitude:Math.round(p.latitude*100)/100,longitude:Math.round(p.longitude*100)/100};}
export function validBounds(v:unknown):v is MapBounds{
 if(!v||typeof v!=="object")return false;const b=v as MapBounds;
 return [b.south,b.west,b.north,b.east].every(Number.isFinite)&&b.south>=-90&&b.north<=90&&b.west>=-180&&b.east<=180&&b.south<b.north&&b.west<b.east&&b.north-b.south<=15&&b.east-b.west<=15;
}
export function pinLabel(cents:number){return "R$ "+Intl.NumberFormat("pt-BR",{notation:"compact",maximumFractionDigits:1}).format(cents/100);}

export function validViewport(v:unknown):v is MapBounds{
 if(!v||typeof v!=="object")return false;const b=v as MapBounds;
 return [b.south,b.west,b.north,b.east].every(Number.isFinite)&&b.south>=-90&&b.north<=90&&b.west>=-180&&b.east<=180&&b.south<b.north&&b.west<b.east;
}
