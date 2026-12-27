// Small boundary around the official, locally installed MapLibre bundle.
// No arbitrary remote script execution or runtime dependency on a CDN.
export type LngLat={lng:number;lat:number};
export type MapClick={lngLat:LngLat};
export type MapBoundsLike={getSouth():number;getWest():number;getNorth():number;getEast():number};
export type Feature={properties?:Record<string,unknown>;geometry?:{coordinates:number[]}};
export type MapEvent=MapClick&{features?:Feature[]};
export interface MapInstance{
 on(event:string,listener:(event:MapEvent)=>void):void;
 on(event:string,layer:string,listener:(event:MapEvent)=>void):void;
 getBounds():MapBoundsLike;getZoom():number;
 addSource(id:string,options:object):void;
 getSource(id:string):{setData(data:object):void;getClusterExpansionZoom(id:number):Promise<number>}|undefined;
 addLayer(layer:object):void;easeTo(options:object):void;
 addControl(control:unknown,position?:string):void;
 remove():void;resize():void;
}
export interface MarkerInstance{setLngLat(value:[number,number]):MarkerInstance;addTo(map:MapInstance):MarkerInstance;remove():void;}
export type MapSDK={Map:new(options:object)=>MapInstance;NavigationControl:new(options?:object)=>unknown;Marker:new(options?:object)=>MarkerInstance};
export const mapLocalePtBR={
 "Map.Title":"Mapa de imóveis",
 "NavigationControl.ZoomIn":"Aproximar",
 "NavigationControl.ZoomOut":"Afastar",
 "AttributionControl.ToggleAttribution":"Créditos do mapa",
 "AttributionControl.MapFeedback":"Enviar comentário sobre o mapa",
 "CooperativeGesturesHandler.MobileHelpText":"Use dois dedos para mover o mapa",
 "CooperativeGesturesHandler.MacHelpText":"Use ⌘ + rolagem para ampliar o mapa",
 "CooperativeGesturesHandler.WindowsHelpText":"Use Ctrl + rolagem para ampliar o mapa"
};
let loader:Promise<MapSDK>|undefined;
export function loadMapSDK():Promise<MapSDK>{
 if(loader)return loader;
 loader=new Promise((resolve,reject)=>{
  const existing=(window as Window&{maplibregl?:MapSDK}).maplibregl;if(existing){resolve(existing);return;}
  const css=document.createElement("link");css.rel="stylesheet";css.href="/vendor/maplibre/maplibre-gl.css";document.head.append(css);
  const script=document.createElement("script");script.src="/vendor/maplibre/maplibre-gl.js";script.async=true;
  script.onload=()=>{const sdk=(window as Window&{maplibregl?:MapSDK}).maplibregl;if(sdk)resolve(sdk);else{script.remove();css.remove();reject(new Error("SDK indisponível"));}};
  script.onerror=()=>{script.remove();css.remove();reject(new Error("SDK indisponível"));};document.head.append(script);
 });
 loader.catch(()=>{loader=undefined;});return loader;
}

// A region query contains only already-public city/neighborhood data; never an address.
export async function locateMapRegion(style:string,region:string,signal?:AbortSignal):Promise<[number,number]|null>{
 try{
  const u=new URL(style),key=u.searchParams.get("key");
  if(u.origin!=="https://api.maptiler.com"||!key||!region||region.length>260)return null;
  const params=new URLSearchParams({key,country:"br",language:"pt",limit:"1"});
  const r=await fetch("https://api.maptiler.com/geocoding/"+encodeURIComponent(region)+".json?"+params,{signal});
  if(!r.ok)return null;const center=(await r.json()).features?.[0]?.center;
  return Array.isArray(center)&&center.length===2&&center.every(Number.isFinite)&&center[0]>=-74&&center[0]<=-28&&center[1]>=-34&&center[1]<=6?[center[0],center[1]]:null;
 }catch{return null;}
}
