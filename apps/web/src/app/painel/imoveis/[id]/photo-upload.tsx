"use client";
import {useActionState,useRef,useState} from "react";
import {intakeAction} from "./actions";
async function optimize(file:File){
 if(!["image/jpeg","image/png","image/webp","image/heic","image/heif"].includes(file.type)&&!/\.(heic|heif)$/i.test(file.name))throw new Error("Selecione JPG, PNG, WebP ou HEIC compatível com seu navegador.");
 const bitmap=await createImageBitmap(file);
 try{
  const scale=Math.min(1,2400/Math.max(bitmap.width,bitmap.height));
  const canvas=document.createElement("canvas");canvas.width=Math.max(1,Math.round(bitmap.width*scale));canvas.height=Math.max(1,Math.round(bitmap.height*scale));
  const ctx=canvas.getContext("2d");if(!ctx)throw new Error("Processamento indisponível.");
  ctx.drawImage(bitmap,0,0,canvas.width,canvas.height);
  for(const quality of [0.9,0.8,0.65]){
   const blob=await new Promise<Blob|null>(resolve=>canvas.toBlob(resolve,"image/webp",quality));
   if(blob&&blob.type==="image/webp"&&blob.size<=5*1024*1024)return new File([blob],"fotografia.webp",{type:"image/webp"});
  }
  throw new Error("Não foi possível otimizar a imagem.");
 }finally{bitmap.close();}
}
export function PhotoUpload({id,slot}:{id:string;slot:string}){
 const [state,action,pending]=useActionState(intakeAction,{message:""});
 const [processing,setProcessing]=useState(false),[ready,setReady]=useState(false),[note,setNote]=useState("");
 const input=useRef<HTMLInputElement>(null),generation=useRef(0);
 async function select(file:File|undefined){
  const current=++generation.current;setReady(false);setNote("");if(!file){setProcessing(false);return;}
  setProcessing(true);
  try{
   const optimized=await optimize(file);if(current!==generation.current||!input.current)return;
   const transfer=new DataTransfer();transfer.items.add(optimized);input.current.files=transfer.files;
   setReady(true);setNote("Imagem otimizada: "+Math.round(optimized.size/1024)+" KB.");
  }catch{
   if(current!==generation.current)return;
   if(input.current)input.current.value="";
   setNote("Não foi possível processar o arquivo. Tente uma imagem JPG, PNG ou WebP.");
  }finally{if(current===generation.current)setProcessing(false);}
 }
 return <form className="panel-form" action={action}><input type="hidden" name="id" value={id}/><input type="hidden" name="op" value="upload"/><input type="hidden" name="slot" value={slot}/><fieldset disabled={pending}><label className="panel-field">Selecionar fotografia<input ref={input} type="file" name="photo" accept="image/jpeg,image/png,image/webp,image/heic,image/heif,.heic,.heif" required onChange={e=>select(e.target.files?.[0])}/></label><button className="panel-primary" disabled={!ready||processing||pending}>{processing?"Otimizando…":pending?"Enviando…":"Adicionar fotografia"}</button></fieldset>{note&&<p className="panel-help" role="status">{note}</p>}{state.message&&<p className="panel-feedback" role="status">{state.message}</p>}</form>;
}
