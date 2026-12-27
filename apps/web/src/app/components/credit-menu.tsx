"use client";
import {useEffect,useId,useRef,useState} from "react";
import {NucleoIcon} from "../../../../../packages/ui/icons";

export function CreditMenu(){
 const [open,setOpen]=useState(false);
 const root=useRef<HTMLDivElement>(null),trigger=useRef<HTMLButtonElement>(null);
 const id=useId();
 useEffect(()=>{
  if(!open)return;
  function outside(e:PointerEvent){if(e.target instanceof Node&&!root.current?.contains(e.target))setOpen(false);}
  function escape(e:KeyboardEvent){if(e.key==="Escape"){setOpen(false);trigger.current?.focus();}}
  document.addEventListener("pointerdown",outside);
  document.addEventListener("keydown",escape);
  return ()=>{document.removeEventListener("pointerdown",outside);document.removeEventListener("keydown",escape);};
 },[open]);
 return <div ref={root} className="credit-nav" onBlur={e=>{if(!e.currentTarget.contains(e.relatedTarget))setOpen(false);}}>
  <button ref={trigger} type="button" aria-expanded={open} aria-controls={id} className="credit-nav-trigger" onClick={()=>setOpen(v=>!v)}>Crédito <span className="credit-chevron" aria-hidden="true"/></button>
  <div id={id} className="credit-nav-options" hidden={!open}>
   <a href="/credito/financiamento" onClick={()=>setOpen(false)}><span className="credit-nav-symbol"><NucleoIcon name="inventory" size={21}/></span><span><strong>Financiamento imobiliário</strong><small>Crédito para comprar um imóvel.</small></span><NucleoIcon name="arrow" size={16}/></a>
   <a href="/credito/garantia" onClick={()=>setOpen(false)}><span className="credit-nav-symbol"><NucleoIcon name="finance" size={21}/></span><span><strong>Crédito com garantia de imóvel</strong><small>Conheça o Home Equity.</small></span><NucleoIcon name="arrow" size={16}/></a>
  </div>
 </div>;
}
