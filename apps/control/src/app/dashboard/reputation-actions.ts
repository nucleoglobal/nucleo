"use server";
import {controlClient,getControlIdentity} from "../../lib/auth";
import type {ReputationQueue} from "./reputation-queue";
const filters=["pending","reported","published","hidden","all"];
const actions=["publish","hide","publish_response","hide_response","resolve_reports"];
export async function loadReputation(filter:string,query:string,page:number):Promise<ReputationQueue|null>{
 if(!filters.includes(filter)||typeof query!=="string"||query.length>160||!Number.isInteger(page)||page<1||page>100000)return null;
 const c=await controlClient();if(!c)return null;
 const identity=await getControlIdentity(c);if(identity?.role!=="founder"||identity.aal!=="aal2")return null;
 const r=await c.rpc("nucleo_control_reputation",{p_filter:filter,p_q:query,p_page:page});
 return r.error?null:r.data as ReputationQueue;
}
export async function moderateReputation(id:string,action:string,reason:string):Promise<boolean>{
 if(typeof id!=="string"||!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id)||!actions.includes(action)||typeof reason!=="string"||reason.trim().length<3||reason.trim().length>500)return false;
 const c=await controlClient();if(!c)return false;
 const identity=await getControlIdentity(c);if(identity?.role!=="founder"||identity.aal!=="aal2")return false;
 const r=await c.rpc("nucleo_control_reputation_moderate",{p_id:id,p_action:action,p_reason:reason.trim()});
 return !r.error;
}
