"use client";
import {useState} from "react";
import {condominiumGroups,foldCondominium,type CondominiumStatus} from "../../../lib/condominium";
import type {IntakeDetails} from "../../../lib/intake";
export function CondominiumFields({details}:{details?:IntakeDetails|null}){
 const [status,setStatus]=useState<CondominiumStatus>(details?.condo_status??(details?.building_name?"yes":"unknown"));
 const [selected,setSelected]=useState<string[]>(details?.condo_amenities??[]);
 const [name,setName]=useState(details?.building_name??"");
 const [other,setOther]=useState(details?.condo_other??"");
 const [query,setQuery]=useState("");
 const needle=foldCondominium(query.trim());
 const matches=(item:string)=>!needle||foldCondominium(item).includes(needle);
 const found=condominiumGroups.some(group=>group.items.some(matches));
 return <>
 <div className="property-grid">
 <label className="panel-field"><span>Imóvel em condomínio?</span><select name="condo_status" value={status} onChange={e=>setStatus(e.target.value as CondominiumStatus)}><option value="unknown">Não informado</option><option value="yes">Sim</option><option value="no">Não</option></select></label>
 {status==="yes"&&<label className="panel-field property-condo-name"><span>Nome do condomínio / empreendimento *</span><input name="building_name" required maxLength={160} value={name} onChange={e=>setName(e.target.value)} placeholder="Ex.: Residencial Jardim América"/></label>}
 </div>
 {status==="yes"&&<>
 <div className="condominium-toolbar"><label className="panel-field"><span>Buscar comodidades</span><input type="search" value={query} onChange={e=>setQuery(e.target.value)} placeholder="Ex.: piscina, marketplace, sauna…"/></label><span className="panel-help">{selected.length} selecionada{selected.length===1?"":"s"}</span></div>
 <div className="condominium-groups condominium-catalog">{condominiumGroups.map((group,i)=><details className="condominium-group" key={group.name} open={needle?group.items.some(matches):i===0||group.items.some(item=>selected.includes(item))} hidden={!!needle&&!group.items.some(matches)}><summary>{group.name}<span>{group.items.filter(item=>selected.includes(item)).length||""}</span></summary><div className="condominium-options">{group.items.map(item=><label className="condominium-option" key={item} hidden={!matches(item)}><input name="condo_amenities" type="checkbox" value={item} checked={selected.includes(item)} onChange={e=>{const checked=e.target.checked;setSelected(old=>checked?[...old,item]:old.filter(v=>v!==item));}}/><span>{item}</span></label>)}</div></details>)}
 {!found&&<p className="panel-help">Não encontrou? Adicione a comodidade no campo abaixo.</p>}</div>
 <label className="panel-field condominium-other"><span>Outras comodidades do condomínio</span><textarea name="condo_other" maxLength={2000} rows={4} value={other} onChange={e=>setOther(e.target.value)} placeholder="Ex.: sala de degustação, pista de boliche, serviço de personal trainer..."/><span className="panel-help">Informe apenas características das áreas comuns que podem aparecer no anúncio.</span></label>
 </>}
 </>;
}
