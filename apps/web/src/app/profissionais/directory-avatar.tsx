"use client";
import {useState} from "react";
export function DirectoryAvatar({name,logoId,large=false}:{name:string;logoId?:string|null;large?:boolean}){
 const [failed,setFailed]=useState<string|null>(null);
 const show=!!logoId&&failed!==logoId;
 return <span className={"directory-avatar"+(large?" directory-avatar-lg":"")+(show?" directory-avatar-brand":"")} aria-hidden="true">{show?<img src={"/api/site-logo/"+logoId} alt="" decoding="async" onError={()=>setFailed(logoId??null)}/>:name.slice(0,2).toUpperCase()}</span>;
}
