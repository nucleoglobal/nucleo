// Local pinned Leaflet distribution; this module never imports code from a remote CDN.
export type LatLng=[number,number];
export interface LeafletMap{
 setView(center:LatLng,zoom:number):LeafletMap; getBounds():{getSouth():number;getWest():number;getNorth():number;getEast():number}; getZoom():number; invalidateSize():void; remove():void;
 fitBounds(bounds:LatLng[],options?:object):void; panTo(center:LatLng):void; on(event:string,handler:()=>void):LeafletMap;
}
interface Layer{addTo(target:LeafletMap|LayerGroup):Layer;on(event:string,handler:()=>void):Layer;}
interface LayerGroup extends Layer{clearLayers():void;}
interface LeafletSDK{
 map(container:HTMLElement,options:object):LeafletMap;
 tileLayer(url:string,options:object):Layer;
 layerGroup():LayerGroup;
 divIcon(options:object):unknown;
 marker(center:LatLng,options:object):Layer;
 control:{zoom(options:object):Layer};
}
let loading:Promise<LeafletSDK>|undefined;
export function loadLeaflet():Promise<LeafletSDK>{
 if(loading)return loading;
 loading=new Promise((resolve,reject)=>{
  const w=window as Window&{L?:LeafletSDK};if(w.L){resolve(w.L);return;}
  const css=document.createElement("link");css.rel="stylesheet";css.href="/vendor/leaflet/leaflet.css";document.head.append(css);
  const script=document.createElement("script");script.src="/vendor/leaflet/leaflet.js";script.async=true;
  const fail=()=>{css.remove();script.remove();reject(new Error("Mapa indisponível"));};
  script.onload=()=>w.L?resolve(w.L):fail();script.onerror=fail;document.head.append(script);
 });
 loading.catch(()=>{loading=undefined;});return loading;
}
