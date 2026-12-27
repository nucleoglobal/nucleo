"use client";
import {useActionState,useEffect,useRef,useState} from "react";
import {loadMapSDK,locateMapRegion,mapLocalePtBR,type MapInstance,type MarkerInstance} from "../../../../lib/map-sdk";
import {approximatePosition,curitiba,validPosition,type MapPosition} from "../../../../lib/property-map";
import {saveMapLocation} from "./map-location-action";
import {PropertySection} from "../property-fields";
export function MapLocation({id,revision,position,style,canEdit,region}:{id:string;revision:number;position:MapPosition|null;style:string|null;canEdit:boolean;region:string}){
 const [point,setPoint]=useState<MapPosition|null>(position),[error,setError]=useState(false),[open,setOpen]=useState(false);
 const [state,action,pending]=useActionState(saveMapLocation,{message:""});
 const ref=useRef<HTMLDivElement>(null),map=useRef<MapInstance|null>(null),marker=useRef<MarkerInstance|null>(null);
 const current=useRef(point);current.current=point;
 useEffect(()=>{
  if(!open||!style||!ref.current)return;
  let disposed=false;const abort=new AbortController();const host=ref.current;
  loadMapSDK().then(sdk=>{
   if(disposed)return;
   const p=validPosition(current.current)?current.current:curitiba;
   const m=new sdk.Map({container:host,style,center:[p.longitude,p.latitude],zoom:13,minZoom:5,maxZoom:17,renderWorldCopies:false,attributionControl:{compact:true},cooperativeGestures:true,locale:mapLocalePtBR});map.current=m;
   m.addControl(new sdk.NavigationControl({showCompass:false}),"top-right");
   const mark=()=>{if(validPosition(current.current)){const p=current.current;marker.current?.remove();marker.current=new sdk.Marker({color:"#7752d4"}).setLngLat([p.longitude,p.latitude]).addTo(m);}};
   m.on("load",()=>{mark();if(!validPosition(current.current)&&region)void locateMapRegion(style,region,abort.signal).then(center=>{if(!disposed&&center)m.easeTo({center,zoom:14});});});if(canEdit)m.on("click",e=>{const p={latitude:e.lngLat.lat,longitude:e.lngLat.lng};if(validPosition(p)){const q=approximatePosition(p);current.current=q;setPoint(q);mark();}});
  }).catch(()=>{if(!disposed)setError(true);});
  return ()=>{disposed=true;abort.abort();marker.current?.remove();marker.current=null;map.current?.remove();map.current=null;};
 },[open,style,canEdit,region]);
 return <PropertySection id="mapa" title="Localização no mapa" description="Marque a região aproximada. O endereço completo permanece privado.">
  <p className="panel-help">{position?"Localização aproximada cadastrada.":"Sem localização no mapa. O anúncio continua disponível na lista."}</p>
  {canEdit&&<><button type="button" className="panel-secondary" onClick={()=>setOpen(v=>!v)} disabled={!style}>{open?"Fechar mapa":"Selecionar localização"}</button>
  {open&&style&&<div ref={ref} className="nucleo-map-picker" aria-label="Selecione uma área no mapa"/>}
  {error&&<p role="status">Não foi possível abrir o mapa. Você pode informar as coordenadas abaixo.</p>}
  <form action={action} className="property-form"><input type="hidden" name="id" value={id}/><input type="hidden" name="revision" value={revision}/>
  <details><summary>Informar coordenadas manualmente</summary><div className="property-grid"><label className="panel-field"><span>Latitude aproximada</span><input name="lat" type="number" step="any" min="-34" max="6" value={Number.isFinite(point?.latitude)?point!.latitude:""} onChange={e=>setPoint(p=>({...p,latitude:e.target.value===""?NaN:Number(e.target.value),longitude:p?.longitude??NaN}))}/></label><label className="panel-field"><span>Longitude aproximada</span><input name="lng" type="number" step="any" min="-74" max="-28" value={Number.isFinite(point?.longitude)?point!.longitude:""} onChange={e=>setPoint(p=>({...p,longitude:e.target.value===""?NaN:Number(e.target.value),latitude:p?.latitude??NaN}))}/></label></div></details>
  <div className="property-actions"><button className="panel-primary" name="op" value="save" disabled={pending||!validPosition(point)}>Salvar localização</button>{position&&<button className="panel-secondary" name="op" value="remove" disabled={pending}>Remover do mapa</button>}</div>
  {state.message&&<p role="status" className="panel-feedback">{state.message}</p>}
  </form></>}
 </PropertySection>;
}
