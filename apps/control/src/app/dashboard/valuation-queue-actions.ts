"use server";
import {parseBrazilianDecimal} from "../../../../web/src/lib/number-format";
import {controlClient,getControlIdentity} from "../../lib/auth";
import type {ValuationQueue} from "./valuation-queue";
export async function loadValuationQueue(page:number,query:string,archived=false):Promise<ValuationQueue|null>{
 if(!Number.isInteger(page)||page<1||page>1000000||typeof archived!=="boolean"||typeof query!=="string"||query.length>160)return null;
 const client=await controlClient();if(!client)return null;
 const identity=await getControlIdentity(client);if(identity?.role!=="founder"||identity.aal!=="aal2")return null;
 const r=await client.rpc("nucleo_control_valuation_queue_v3",{p_page:page,p_q:query,p_archived:archived});
 return r.error?null:r.data as ValuationQueue;
}

export async function archiveValuation(id:string,archive:boolean):Promise<boolean>{
 if(typeof id!=="string"||!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id)||typeof archive!=="boolean")return false;
 const client=await controlClient();if(!client)return false;
 const identity=await getControlIdentity(client);if(identity?.role!=="founder"||identity.aal!=="aal2")return false;
 const r=await client.rpc("nucleo_control_valuation_archive",{p_id:id,p_archive:archive});
 return !r.error&&r.data===true;
}

export async function deliverValuation(id:string,mode:string,values:string[],note:string):Promise<boolean>{
 if(typeof id!=="string"||!/^[0-9a-f-]{36}$/i.test(id)||!["computed","manual"].includes(mode)||!Array.isArray(values)||values.length!==3||typeof note!=="string"||note.trim().length<10||note.length>2000)return false;
 const amounts=mode==="manual"?values.map(v=>typeof v==="string"?parseBrazilianDecimal(v):null).map(v=>v===null?null:Math.round(v*100)):[null,null,null];
 if(mode==="manual"&&(amounts.some(v=>v===null||!Number.isSafeInteger(v)||v<=0||v>100000000000)||amounts[0]!>amounts[1]!||amounts[1]!>amounts[2]!))return false;
 const client=await controlClient();if(!client)return false;
 const identity=await getControlIdentity(client);if(identity?.role!=="founder"||identity.aal!=="aal2")return false;
 const r=await client.rpc("nucleo_control_valuation_deliver",{p_id:id,p_low:amounts[0],p_mid:amounts[1],p_high:amounts[2],p_note:note.trim()});
 return !r.error&&r.data===true;
}
