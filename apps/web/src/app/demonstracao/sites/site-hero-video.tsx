"use client";
import {useEffect,useState} from "react";
export function SiteHeroVideo({src,poster}:{src:string;poster?:string}){
 const [enabled,setEnabled]=useState(false),[failed,setFailed]=useState(false);
 useEffect(()=>{const media=matchMedia("(prefers-reduced-motion: reduce)");const update=()=>{setEnabled(!media.matches&&!(navigator as Navigator&{connection?:{saveData?:boolean}}).connection?.saveData);};update();media.addEventListener("change",update);return()=>media.removeEventListener("change",update);},[]);
 useEffect(()=>{setFailed(false);},[src]);
 return <>{poster?<img className="demo-hero-photo" src={poster} alt="Imagem de capa"/>:<div className="agency-no-photo" aria-hidden="true"/>}{enabled&&!failed&&<video key={src} className="demo-hero-photo site-hero-video" src={src} poster={poster} autoPlay muted loop playsInline preload="none" aria-hidden="true" onError={()=>setFailed(true)}/>}</>;
}
