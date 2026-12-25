"use client";
import {useRef,useState} from "react";
import {photoSlots} from "../../../../lib/intake";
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
export function PhotoUpload({id,slots}:{id:string;slots:string[]}){
 const [busy,setBusy]=useState(false),[note,setNote]=useState(""),[errors,setErrors]=useState<string[]>([]);
 const input=useRef<HTMLInputElement>(null),lock=useRef(false);
 async function upload(files:File[]){
  if(lock.current||!files.length)return;
  const available=photoSlots.filter(slot=>!slots.includes(slot));
  if(files.length>available.length){setNote("Você pode adicionar mais "+available.length+" fotos. Selecione essa quantidade ou menos.");return;}
  lock.current=true;setBusy(true);setErrors([]);let added=0;const failures:string[]=[];
  try{
   for(const [i,file] of files.entries()){
    setNote("Processando e enviando "+(i+1)+" de "+files.length+"…");
    try{
     const optimized=await optimize(file);
     const f=new FormData();f.set("id",id);f.set("op","upload");f.set("slot",available[i]);f.set("photo",optimized);
     const result=await intakeAction({message:""},f);
     if(result.success)added++;else failures.push(file.name+": "+result.message);
    }catch{failures.push(file.name+": não foi possível processar ou enviar.");}
   }
   setNote(added+" de "+files.length+" fotos enviadas.");setErrors(failures);
  }finally{lock.current=false;setBusy(false);if(input.current)input.current.value="";}
 }
 return <div><div className="property-dropzone" onDragOver={e=>e.preventDefault()} onDrop={e=>{e.preventDefault();void upload(Array.from(e.dataTransfer.files));}}><span className="photo-plus" aria-hidden="true">+</span><div><strong>Arraste as fotos para cá</strong><p>JPG, PNG, WebP ou HEIC compatível. As imagens são otimizadas automaticamente.</p></div><input ref={input} type="file" multiple accept="image/jpeg,image/png,image/webp,image/heic,image/heif,.heic,.heif" disabled={busy} onChange={e=>void upload(Array.from(e.target.files??[]))} className="property-file-input" aria-label="Selecionar fotografias"/><button className="panel-primary" type="button" disabled={busy} onClick={()=>input.current?.click()}>{busy?"Enviando…":"Selecionar fotos"}</button></div>{note&&<p className="panel-feedback" role="status">{note}</p>}{errors.length>0&&<ul className="panel-feedback property-error" role="alert">{errors.map((e,i)=><li key={i}>{e}</li>)}</ul>}</div>;
}
