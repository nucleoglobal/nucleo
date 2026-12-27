"use server";
import {authClient} from "../../../lib/auth/server";
import {isUuid} from "../../../lib/panel";
import {crmStages,type CrmAlert} from "../../../lib/crm";
import {revalidatePath} from "next/cache";
async function verified(){const c=await authClient();if(!c)return null;const {data:{user},error}=await c.auth.getUser();return error||!user?.email_confirmed_at?null:c;}
export async function loadCrmAlerts(org:string):Promise<CrmAlert|null>{if(!isUuid(org))return null;const c=await verified();if(!c)return null;const r=await c.rpc("nucleo_crm_alerts",{p_org:org});return r.error?null:r.data as CrmAlert;}
type Result={ok:boolean;message:string};
export async function mutateCrm(_previous:Result,form:FormData):Promise<Result>{
 const c=await verified(),get=(k:string)=>String(form.get(k)??"").trim(),org=get("org"),id=get("id"),op=get("op");
 if(!c||!isUuid(org)||!isUuid(id))return {ok:false,message:"Acesso indisponível."};
 let result;
 if(op==="create"){
  const name=get("name"),contact=get("contact"),purpose=get("purpose"),reference=get("reference");
  if(name.length<2||name.length>180||contact.length<3||contact.length>180||!["sale","rent"].includes(purpose)||reference.length>30)return {ok:false,message:"Confira os dados do cliente."};
  result=await c.rpc("nucleo_crm_create_own",{p_org:org,p_id:id,p_name:name,p_contact:contact,p_purpose:purpose,p_reference:reference});
 }else{
  const revision=Number(get("revision"));if(!Number.isSafeInteger(revision)||revision<0)return {ok:false,message:"Atualize a ficha."};
  if(op==="claim")result=await c.rpc("nucleo_crm_claim",{p_org:org,p_lead:id,p_revision:revision});
  else if(op==="directory_assign"){const target=get("target");if(!isUuid(target))return {ok:false,message:"Selecione um profissional."};result=await c.rpc("nucleo_directory_assign",{p_org:org,p_lead:id,p_revision:revision,p_member:target});}
  else if(op==="update"){
   const stage=get("stage"),note=get("note"),next=get("next");
   if(!Object.hasOwn(crmStages,stage)||note.length>2000||(next&&!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$/.test(next)))return {ok:false,message:"Confira os dados do atendimento."};
   const date=next?new Date(next+"-03:00"):null;if(date&&!Number.isFinite(date.getTime()))return {ok:false,message:"Data inválida."};
   result=await c.rpc("nucleo_crm_update",{p_org:org,p_lead:id,p_revision:revision,p_stage:stage,p_note:note,p_next:date?.toISOString()??null,p_contacted:form.get("contacted")==="on"});
  }else return {ok:false,message:"Ação inválida."};
 }
 if(result.error)return {ok:false,message:"Não foi possível salvar. Confira as permissões, o código do imóvel e o estado do atendimento."};
 revalidatePath("/painel");
 return {ok:true,message:op==="create"?"Cliente adicionado aos seus atendimentos.":op==="claim"?"Atendimento atribuído a você.":op==="directory_assign"?"Atendimento distribuído.":"Atendimento atualizado."};
}
