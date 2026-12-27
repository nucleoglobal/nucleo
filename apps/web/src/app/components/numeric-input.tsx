"use client";
import {useRef,type ComponentPropsWithoutRef} from "react";
import {formatNumericEntry,finishNumericEntry} from "../../lib/number-format";
type Props=Omit<ComponentPropsWithoutRef<"input">,"type"|"inputMode"|"value"|"defaultValue"|"onChange"> & {value?:string;defaultValue?:string|number|null;onValueChange?:(value:string)=>void;decimals?:number;money?:boolean};
export function NumericInput({value,defaultValue,onValueChange,decimals=2,money=false,onBlur,...props}:Props){
 const ref=useRef<HTMLInputElement>(null);
 const initial=typeof defaultValue==="number"?String(defaultValue).replace(".",","):String(defaultValue??"");
 const update=(el:HTMLInputElement,next:string,caret?:number)=>{
  el.value=next;onValueChange?.(next);
  if(caret!==undefined)requestAnimationFrame(()=>{if(ref.current===el&&document.activeElement===el)el.setSelectionRange(caret,caret);});
 };
 return <input {...props} ref={ref} type="text" inputMode={decimals===0?"numeric":"decimal"}
  {...(value!==undefined?{value:formatNumericEntry(value,decimals)}:{defaultValue:finishNumericEntry(initial,decimals,money)})}
  onChange={e=>{const el=e.currentTarget,raw=el.value,offset=el.selectionStart??raw.length;
   const significant=raw.slice(0,offset).replace(/[^\d,]/g,"").length,next=formatNumericEntry(raw,decimals);
   let pos=0,seen=0;while(pos<next.length&&seen<significant){if(/[\d,]/.test(next[pos]))seen++;pos++;}
   update(el,next,pos);
  }} onBlur={e=>{update(e.currentTarget,finishNumericEntry(e.currentTarget.value,decimals,money));onBlur?.(e);}}/>;
}
