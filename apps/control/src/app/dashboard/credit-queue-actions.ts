"use server";
import {controlClient,getControlIdentity} from "../../lib/auth";
import type {CreditQueueData} from "./credit-queue";
async function authorized(){
 const c=await controlClient();if(!c)return null;
 const i=await getControlIdentity(c);return i?.role==="founder"&&i.aal==="aal2"?c:null;
}
export async function loadCreditQueue(kind:string,status:string,q:string,page:number):Promise<CreditQueueData|null>{
 if(!["all","financing","equity"].includes(kind)||!["all","active","new","contacted","analysis","closed","lost","archived"].includes(status)||typeof q!=="string"||q.length>160||!Number.isInteger(page)||page<1||page>1000000)return null;
 const c=await authorized();if(!c)return null;
 const r=await c.rpc("nucleo_control_credit_queue",{p_kind:kind,p_status:status,p_q:q,p_page:page});return r.error?null:r.data as CreditQueueData;
}
export async function updateCreditRequest(id:string,revision:number,status:string,responsible:string,note:string){
 if(typeof id!=="string"||!/^[0-9a-f-]{36}$/i.test(id)||!Number.isSafeInteger(revision)||!["new","contacted","analysis","closed","lost","archived"].includes(status)||typeof responsible!=="string"||responsible.length>100||typeof note!=="string"||note.length>1000)return false;
 const c=await authorized();if(!c)return false;
 const r=await c.rpc("nucleo_control_credit_update",{p_id:id,p_revision:revision,p_status:status,p_responsible:responsible,p_note:note});return !r.error&&r.data===true;
}
