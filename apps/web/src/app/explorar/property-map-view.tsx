"use client";
import {useEffect,useRef,useState} from "react";
import {CatalogCard} from "../catalog-card";
import {loadLeaflet,type LeafletMap} from "../../lib/leaflet-sdk";
import {curitiba,pinLabel,validViewport,type MapBounds,type MapCluster,type ViewportResult} from "../../lib/property-map";
import type {CatalogProperty,CatalogResult} from "../../lib/catalog";
import type {SearchIntent} from "../../lib/search-intent";
const href=(p:{id:string|null;purpose:string|null;matched_offer_id?:string|null})=>"/imovel/"+p.id+"?purpose="+p.purpose+(p.matched_offer_id?"&advertiser="+p.matched_offer_id:"");
function boundsOf(map:LeafletMap):MapBounds{
 const b=map.getBounds();return {south:Math.max(-90,b.getSouth()),west:Math.max(-180,b.getWest()),north:Math.min(90,b.getNorth()),east:Math.min(180,b.getEast())};
}
export function PropertyMapView({style,intent,initial}:{style:string|null;intent:SearchIntent;region:string;initial:CatalogResult|null;initialPage:number}){
 const element=useRef<HTMLDivElement>(null),map=useRef<LeafletMap|null>(null),sdk=useRef<Awaited<ReturnType<typeof loadLeaflet>>|null>(null),layer=useRef<ReturnType<Awaited<ReturnType<typeof loadLeaflet>>["layerGroup"]>|null>(null);
 const [result,setResult]=useState<ViewportResult|null>(null),[selected,setSelected]=useState<MapBounds|null>(null),[page,setPage]=useState(1),[error,setError]=useState(false),[loading,setLoading]=useState(true),[ready,setReady]=useState(false);
 const request=useRef<AbortController|null>(null),timer=useRef<ReturnType<typeof setTimeout>|null>(null),query=useRef<(b:MapBounds,p:number,fit?:boolean)=>void>(()=>{});
 const regionSearch=useRef(intent.locations.length>0);regionSearch.current=intent.locations.length>0;
 const all=initial?.total??0;
 // Every viewport request uses only stored coordinates. A visitor never starts geocoding.
 useEffect(()=>{
  query.current=(bounds,p,fit)=>{
   if(!validViewport(bounds))return;request.current?.abort();const controller=new AbortController();request.current=controller;setLoading(true);setError(false);
   void fetch("/api/map/search",{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify({intent,bounds,page:p}),signal:controller.signal})
    .then(async r=>{if(!r.ok)throw new Error();return await r.json() as ViewportResult;})
    .then(data=>{if(!controller.signal.aborted){setResult(data);setPage(p);if(fit&&data.clusters.length&&map.current){const s=Math.min(...data.clusters.map(c=>c.south)),w=Math.min(...data.clusters.map(c=>c.west)),n=Math.max(...data.clusters.map(c=>c.north)),e=Math.max(...data.clusters.map(c=>c.east));map.current.fitBounds([[s,w],[n,e]],{padding:[40,40],maxZoom:15});}}})
    .catch(()=>{if(!controller.signal.aborted)setError(true);})
    .finally(()=>{if(!controller.signal.aborted)setLoading(false);});
  };
  if(map.current)query.current(boundsOf(map.current),1);
  return ()=>request.current?.abort();
 },[intent]);
 useEffect(()=>{
  if(!style||!element.current){setLoading(false);return;}
  let disposed=false;let observer:ResizeObserver|undefined;
  loadLeaflet().then(L=>{
   if(disposed||!element.current)return;
   const m=L.map(element.current,{zoomControl:false,scrollWheelZoom:false,minZoom:4,maxZoom:19,worldCopyJump:false,maxBounds:[[-60,-100],[20,-5]]}).setView([curitiba.latitude,curitiba.longitude],12);
   map.current=m;sdk.current=L;
   L.tileLayer(style,{attribution:'© <a href="https://www.maptiler.com/copyright/" target="_blank" rel="noopener">MapTiler</a> © <a href="https://www.openstreetmap.org/copyright/" target="_blank" rel="noopener">OpenStreetMap</a> contributors',maxZoom:19,noWrap:true}).addTo(m);
   L.control.zoom({position:"topright",zoomInTitle:"Aproximar",zoomOutTitle:"Afastar"}).addTo(m);
   layer.current=L.layerGroup();layer.current.addTo(m);
   const moved=()=>{setSelected(null);request.current?.abort();if(timer.current)clearTimeout(timer.current);timer.current=setTimeout(()=>{if(!disposed)query.current(boundsOf(m),1);},250);};
   m.on("moveend",moved);
   if(typeof ResizeObserver!=="undefined"){observer=new ResizeObserver(()=>{m.invalidateSize();});observer.observe(element.current);}
   setReady(true);if(regionSearch.current)query.current({south:-34,west:-74,north:6,east:-28},1,true);else query.current(boundsOf(m),1);
  }).catch(()=>{if(!disposed){setError(true);setLoading(false);}});
  return ()=>{disposed=true;observer?.disconnect();if(timer.current)clearTimeout(timer.current);request.current?.abort();map.current?.remove();map.current=null;layer.current=null;sdk.current=null;};
 },[style]);
 function openCluster(c:MapCluster){
  const m=map.current;if(!m)return;
  // At the same building/position, show all matching cards instead of zooming forever.
  if(m.getZoom()>=18||Math.abs(c.north-c.south)<0.00002&&Math.abs(c.east-c.west)<0.00002){
   const range={south:c.south-0.000001,north:c.north+0.000001,west:c.west-0.000001,east:c.east+0.000001};setSelected(range);query.current(range,1);
  }else m.fitBounds([[c.south,c.west],[c.north,c.east]],{padding:[45,45],maxZoom:18});
 }
 useEffect(()=>{
  const L=sdk.current,m=map.current,group=layer.current;if(!ready||!L||!m||!group||!result)return;
  group.clearLayers();
  for(const c of result.clusters){
   const label=document.createElement(c.count===1?"a":"button");
   label.className="nucleo-price-pin"+(c.approximate?" is-approximate":"");
   label.textContent=c.count===1?pinLabel(c.price_cents):c.count.toLocaleString("pt-BR")+" imóveis";
   label.setAttribute("aria-label",c.count===1?"Ver anúncio de "+pinLabel(c.price_cents):"Ver "+c.count+" imóveis nesta região");
   if(c.count===1)(label as HTMLAnchorElement).href=href(c);else (label as HTMLButtonElement).type="button";
   label.addEventListener("click",event=>{event.stopPropagation();if(c.count>1)openCluster(c);});
   L.marker([c.latitude,c.longitude],{icon:L.divIcon({className:"nucleo-leaflet-pin",html:label,iconSize:[104,36],iconAnchor:[52,36]}),keyboard:false,title:label.textContent}).addTo(group);
  }
 // SDK refs and the cluster handler are stable for the map lifetime.
 // eslint-disable-next-line react-hooks/exhaustive-deps
 },[ready,result]);
 const items:CatalogProperty[]=result?.items??initial?.items??[];
 const total=result?.total??0;
 function next(p:number){if(map.current)query.current(selected??boundsOf(map.current),p);}
 return <div className="nucleo-map-layout"><div className="nucleo-map-canvas">{style?<div ref={element} className="nucleo-map-surface leaflet-surface" aria-label="Mapa de imóveis"/>:<div className="explore-empty"><p>Mapa indisponível no momento.</p></div>}<div className="nucleo-map-note">Pinos tracejados indicam localização aproximada. Amplie o mapa para explorar os imóveis.</div></div>
 <aside className="nucleo-map-results"><div className="nucleo-map-results-head"><strong>{selected?"Imóveis nesta localização":"Imóveis nesta área"}</strong>{selected&&<button type="button" className="panel-secondary" onClick={()=>{setSelected(null);if(map.current)query.current(boundsOf(map.current),1);}}>Ver toda a área</button>}<p role="status">{loading?"Atualizando…":error?"Não foi possível atualizar o mapa.":total.toLocaleString("pt-BR")+" imóveis na área"}</p>{!loading&&!error&&!total&&all>0&&<p className="panel-help">Há imóveis no catálogo que ainda não aparecem nesta região do mapa. Consulte a lista.</p>}</div>
 <div className="nucleo-map-cards">{items.map(p=><div key={p.id+":"+p.purpose} className="nucleo-map-card"><CatalogCard property={p} exploration/></div>)}</div>
 {result&&total>24&&<div className="catalog-pagination"><button className="panel-secondary" disabled={loading||page===1} onClick={()=>next(page-1)}>Anterior</button><span>{page} de {Math.ceil(total/24)}</span><button className="panel-secondary" disabled={loading||page*24>=total} onClick={()=>next(page+1)}>Próxima</button></div>}</aside></div>;
}
