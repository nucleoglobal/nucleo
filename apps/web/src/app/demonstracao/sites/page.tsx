import type {Metadata} from "next";
import {SiteGallery,type Model} from "./site-gallery";

export const metadata:Metadata={title:"Núcleo Sites | Modelos de demonstração",robots:{index:false,follow:false}};
export default async function Page({searchParams}:{searchParams:Promise<{modelo?:string|string[];apresentar?:string}>}){
 const {modelo,apresentar}=await searchParams;
 const allowed:Model[]=["panorama","signature","essence","urban","elevate","living"];
 const initialModel=typeof modelo==="string"&&allowed.includes(modelo as Model)?modelo as Model:"panorama";
 return <SiteGallery key={initialModel} initialModel={initialModel} initialPresentation={apresentar==="1"}/>;
}
