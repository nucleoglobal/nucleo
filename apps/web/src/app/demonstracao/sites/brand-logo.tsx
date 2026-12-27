"use client";
import {useState,type CSSProperties} from "react";
import {adaptLogoContrast} from "../../../lib/logo-treatment";
export function BrandLogo({src,alt,className,adapt=true,style}:{src:string;alt:string;className?:string;adapt?:boolean;style?:CSSProperties}){
 const [variant,setVariant]=useState<{source:string;url:string}|null>(null);
 function onLoad(img:HTMLImageElement){
  if(!adapt||img.getAttribute("src")!==src)return;
  try{
   let node=img.parentElement;let background="";
   while(node){const color=getComputedStyle(node).backgroundColor;if(color!=="transparent"&&color!=="rgba(0, 0, 0, 0)"){background=color;break;}node=node.parentElement;}
   const rgb=background.match(/[\d.]+/g)?.map(Number);if(!rgb||rgb.length<3)return;
   const scale=Math.min(1,2400/img.naturalWidth,2400/img.naturalHeight),canvas=document.createElement("canvas");canvas.width=Math.max(1,Math.round(img.naturalWidth*scale));canvas.height=Math.max(1,Math.round(img.naturalHeight*scale));const ctx=canvas.getContext("2d");if(!ctx)return;
   ctx.drawImage(img,0,0,canvas.width,canvas.height);const data=ctx.getImageData(0,0,canvas.width,canvas.height);
   if(adaptLogoContrast(data.data,[rgb[0],rgb[1],rgb[2]])){ctx.putImageData(data,0,0);setVariant({source:src,url:canvas.toDataURL("image/png")});}else setVariant(null);
  }catch{setVariant(null);}
 }
 return <img className={className} style={style} src={adapt&&variant?.source===src?variant.url:src} alt={alt} onLoad={e=>onLoad(e.currentTarget)}/>;
}
