"use client";
import {useId,useState,useRef,type KeyboardEvent} from "react";
import {locationSuggestions,type LocationOption} from "../../lib/location-suggestions";
import styles from "./location-autocomplete.module.css";

export function LocationAutocomplete({value,onChange,options,name="location",className="",inputClassName="",inline=false}:{value:string;onChange:(v:string)=>void;options:readonly LocationOption[];name?:string;className?:string;inputClassName?:string;inline?:boolean}){
 const id=useId(),input=useRef<HTMLInputElement>(null);
 const [focused,setFocused]=useState(false),[active,setActive]=useState(-1);
 const matches=locationSuggestions(options,value);
 const open=focused&&value.trim().length>0;
 function pick(option:LocationOption){onChange(option.value);setFocused(false);setActive(-1);}
 function keyDown(e:KeyboardEvent<HTMLInputElement>){
  if(e.key==="Escape"&&open){e.preventDefault();setFocused(false);setActive(-1);return;}
  if((e.key==="ArrowDown"||e.key==="ArrowUp")&&matches.length){
   e.preventDefault();setFocused(true);
   const next=e.key==="ArrowDown"?(active+1)%matches.length:(active<=0?matches.length-1:active-1);
   setActive(next);requestAnimationFrame(()=>document.getElementById(id+"-option-"+next)?.scrollIntoView({block:"nearest"}));return;
  }
  if(e.key==="Enter"&&open&&matches.length&&active>=0){e.preventDefault();pick(matches[active]);}
 }
 return <div className={`${className} ${styles.field}`} onBlur={e=>{if(!e.currentTarget.contains(e.relatedTarget)){setFocused(false);setActive(-1);}}}>
  <label htmlFor={id} className={styles.label}>Localização</label>
  <div className={`${styles.wrap}${inline?" "+styles.inline:""}`}>
   <input ref={input} className={inputClassName} id={id} name={name} role="combobox" aria-autocomplete="list" aria-expanded={open} aria-controls={open?id+"-list":undefined} aria-activedescendant={open&&active>=0&&active<matches.length?id+"-option-"+active:undefined} autoComplete="off" maxLength={100} placeholder="Digite cidade ou bairro" value={value} onFocus={()=>{setFocused(true);setActive(-1);}} onChange={e=>{onChange(e.target.value);setFocused(true);setActive(-1);}} onKeyDown={keyDown}/>
   {value&&<button type="button" className={styles.clear} aria-label="Limpar localização" onMouseDown={e=>e.preventDefault()} onClick={()=>{onChange("");setActive(-1);input.current?.focus();}}>×</button>}
   {open&&<div className={styles.dropdown}><ul role="listbox" id={id+"-list"} aria-label="Sugestões de localização" className={styles.list}>{matches.map((option,index)=><li key={option.value} role="option" aria-selected={index===active} id={id+"-option-"+index} onMouseDown={e=>e.preventDefault()} onClick={()=>pick(option)}><strong>{option.label}</strong>{option.detail&&<small>{option.detail}</small>}</li>)}</ul>{!matches.length&&<p role="status" className={styles.empty}>Nenhuma sugestão encontrada.</p>}</div>}
  </div>
 </div>;
}
