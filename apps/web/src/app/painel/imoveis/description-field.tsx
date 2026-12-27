"use client";
import {useEffect,useRef,useState} from "react";
import {generateDescriptions,getDescriptionBalance} from "./description-actions";
import {descriptionFields,type DescriptionBalance} from "../../../lib/listing-description";
export type DescriptionConfig={org:string;listing:string|null;balance:DescriptionBalance|null};
const styles=["Objetiva","Comercial","Editorial"];
export function DescriptionField({initial,config}:{initial?:string;config?:DescriptionConfig}){
 const textarea=useRef<HTMLTextAreaElement>(null),lock=useRef(false);
 const [quota,setQuota]=useState(config?.balance??null),[pending,setPending]=useState(false),[message,setMessage]=useState(""),[suggestions,setSuggestions]=useState<string[]>([]);
 const org=config?.org,listing=config?.listing??null;
 useEffect(()=>{
  if(!org)return;
  let active=true;
  const refresh=()=>{if(!lock.current)void getDescriptionBalance(org,listing).then(next=>{if(active&&!lock.current&&next)setQuota(next);}).catch(()=>{});};
  window.addEventListener("focus",refresh);
  return ()=>{active=false;window.removeEventListener("focus",refresh);};
 },[org,listing]);
 async function generate(button:HTMLButtonElement){
  if(!config||lock.current)return;
  const form=button.form;if(!form)return;
  const full=new FormData(form),allowed=new FormData();
  for(const key of descriptionFields){for(const value of full.getAll(key)){if(typeof value==="string")allowed.append(key,value);}}
  lock.current=true;setPending(true);setMessage("");setSuggestions([]);
  try{
   const result=await generateDescriptions(config.org,config.listing,allowed);
   setQuota(result.balance);setSuggestions(result.suggestions??[]);setMessage(result.message??"");
  }catch{setMessage("Não foi possível gerar a descrição agora. Tente novamente em instantes.");try{setQuota(await getDescriptionBalance(config.org,config.listing));}catch{/* retry on next request */}}
  finally{lock.current=false;setPending(false);}
 }
 function apply(text:string){if(textarea.current){textarea.current.value=text;textarea.current.focus();}setSuggestions([]);setMessage("Descrição inserida. Você pode editar o texto antes de salvar.");}
 return <>
 <div className="description-field-heading"><label htmlFor="listing-description">Descrição</label>{config&&<button type="button" className="panel-secondary description-generate" disabled={pending||quota?.remaining===0} onClick={e=>void generate(e.currentTarget)}>{pending?"Gerando…":"Gerar descrição"}{quota&&<span className="description-quota" aria-label={quota.remaining+" de "+quota.total+" gerações disponíveis neste mês"}>{quota.remaining}/{quota.total}</span>}</button>}</div>
 <textarea id="listing-description" className="description-textarea" ref={textarea} name="description" maxLength={10000} rows={7} defaultValue={initial??""} placeholder="Descreva o imóvel, seus ambientes, diferenciais e localização."/>
 {message&&<p className="panel-help" role="status">{message}</p>}
 {suggestions.length>0&&<div className="description-suggestions" aria-label="Sugestões de descrição"><div className="description-suggestions-heading"><strong>Escolha uma descrição</strong><button className="panel-secondary" type="button" onClick={()=>setSuggestions([])}>Fechar</button></div>{suggestions.map((text,i)=><article key={i} className="description-option"><div><strong>{styles[i]??"Sugestão"}</strong><button type="button" className="panel-secondary" onClick={()=>apply(text)}>Usar descrição</button></div><p>{text}</p></article>)}</div>}
 </>;
}
