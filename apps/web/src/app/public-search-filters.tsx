"use client";
import {NucleoIcon} from "../../../../packages/ui/icons";

import {NumericInput} from "./components/numeric-input";
import {useId,useState} from "react";
import {portalLocationOptions} from "../lib/location-suggestions";
import {LocationAutocomplete} from "./components/location-autocomplete";
import type {CatalogRegion} from "../lib/catalog";
import type {ExploreFilters} from "../lib/explore-filters";
import {categoryLabels} from "../lib/panel";

function FilterIcon(){return <NucleoIcon name="filters" size={19}/>;}
function CountSelect({name,label,value,onChange}:{name:string;label:string;value:string;onChange:(v:string)=>void}){
 const choices=[1,2,3];
 return <label className="explore-field"><span>{label}</span><select name={name} value={Number(value)>3?"3":value} onChange={e=>onChange(e.target.value)}><option value="">Qualquer</option>{choices.map(n=><option key={n} value={n}>{n} ou mais</option>)}</select></label>;
}
export function PublicSearchFilters({draft,regions,field}:{draft:ExploreFilters;regions:CatalogRegion[];field:<K extends keyof ExploreFilters>(key:K,value:ExploreFilters[K])=>void}){
 const [extra,setExtra]=useState(!!(draft.parking||draft.suites||draft.area));
 const extraId=useId();
 const locations=portalLocationOptions(regions);
 return <div className="public-search-filters">
     <div className="explore-filter-row">
      <LocationAutocomplete className="explore-field explore-region" value={draft.location} options={locations} onChange={v=>field("location",v)}/>
      <label className="explore-field"><span>Tipo de imóvel</span><select name="category" value={draft.category} onChange={e=>field("category",e.target.value)}><option value="">Todos os tipos</option>{Object.entries(categoryLabels).map(([k,v])=><option key={k} value={k}>{v}</option>)}</select></label>
      <CountSelect name="beds" label="Quartos" value={draft.beds} onChange={v=>field("beds",v)}/>
      <label className="explore-field explore-budget"><span>Preço máximo</span><div><span>R$</span><NumericInput name="maxPrice" decimals={0} maxLength={18} placeholder="Sem limite" value={draft.maxPrice} onValueChange={v=>field("maxPrice",v.replaceAll(".",""))}/></div></label>
      <button type="button" className="explore-more" aria-expanded={extra} aria-controls={extraId} onClick={()=>setExtra(!extra)}><FilterIcon/>Mais filtros{[draft.parking,draft.suites,draft.area].some(Boolean)&&<span className="explore-filter-count">{[draft.parking,draft.suites,draft.area].filter(Boolean).length}</span>}</button>
     </div>
     <div id={extraId} hidden={!extra}><div className="explore-extra-row"><CountSelect name="parking" label="Vagas de garagem" value={draft.parking} onChange={v=>field("parking",v)}/><CountSelect name="suites" label="Suítes" value={draft.suites} onChange={v=>field("suites",v)}/><label className="explore-field"><span>Área privativa mínima (m²)</span><input name="area" type="number" inputMode="numeric" min="1" max="1000000" placeholder="Qualquer" value={draft.area} onChange={e=>field("area",e.target.value)}/></label></div></div>
 </div>;
}
