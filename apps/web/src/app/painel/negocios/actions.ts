"use server";
import {authClient} from "../../../lib/auth/server";
import {isUuid,parseBRL} from "../../../lib/panel";
import {dealLocalDate,normalizeExternalProperty} from "../../../lib/deals";
import {revalidatePath} from "next/cache";
type Result={ok:boolean;message:string;id?:string};
export async function mutateDeal(_previous:Result,form:FormData):Promise<Result>{
 const c=await authClient(),get=(key:string)=>String(form.get(key)??"").trim(),org=get("org"),op=get("op");
 if(!c||!isUuid(org))return {ok:false,message:"Acesso indisponível."};
 const {data:{user},error}=await c.auth.getUser();
 if(error||!user?.email_confirmed_at)return {ok:false,message:"Acesso indisponível."};
 if(op==="create_external"){
  const lead=get("lead"),requestId=get("request_id"),property=normalizeExternalProperty(get("external_title"),get("external_partner"),get("external_reference"));
  if(!isUuid(lead)||!isUuid(requestId)||!property)return {ok:false,message:"Informe a descrição do imóvel externo."};
  const result=await c.rpc("nucleo_deal_create_external",{p_org:org,p_lead:lead,p_id:requestId,p_title:property.title,p_partner:property.partner,p_reference:property.reference});
  if(result.error||!isUuid(result.data))return {ok:false,message:"Não foi possível abrir o negócio externo. Confira os dados e as permissões."};
  revalidatePath("/painel");return {ok:true,message:"Negócio externo aberto.",id:result.data};
 }
 if(op==="create"){
  const lead=get("lead"),reference=get("reference");
  if(!isUuid(lead)||!reference||reference.length>30)return {ok:false,message:"Informe o código do imóvel."};
  const result=await c.rpc("nucleo_deal_create",{p_org:org,p_lead:lead,p_reference:reference});
  if(result.error||!isUuid(result.data))return {ok:false,message:"Não foi possível criar. Confira o código, a finalidade e o acesso ao imóvel e cliente."};
  revalidatePath("/painel");return {ok:true,message:"Negócio aberto.",id:result.data};
 }
 const id=get("id"),rev=get("revision"),revision=Number(rev),item=get("item"),state=get("state"),note=get("note"),schedule=get("schedule"),amount=get("amount"),closedOn=get("closed_on");
 if(!isUuid(id)||!/^\d+$/.test(rev)||!Number.isSafeInteger(revision)||!["visit","proposal","item_state","close","cancel","reopen"].includes(op)||note.length>2000||(item&&!isUuid(item)))return {ok:false,message:"Confira os dados e atualize a ficha."};
 const date=schedule?dealLocalDate(schedule):null,cents=amount?parseBRL(amount):null;
 if((op==="visit"&&!date)||(["proposal","close"].includes(op)&&(!cents||cents>999999999999))||(op==="close"&&!/^\d{4}-\d{2}-\d{2}$/.test(closedOn))||(["cancel","reopen"].includes(op)&&note.length<3)|| (op==="item_state"&&(!item||!["completed","cancelled","accepted","rejected","withdrawn"].includes(state))))return {ok:false,message:"Confira os campos obrigatórios."};
 const result=await c.rpc("nucleo_deal_mutate",{p_org:org,p_deal:id,p_revision:revision,p_op:op,p_item:item||null,p_state:state||null,p_schedule:date,p_amount:cents,p_note:note,p_closed_on:closedOn||null});
 if(result.error)return {ok:false,message:"Não foi possível salvar. Confira o estado do negócio e atualize a ficha antes de tentar novamente."};
 revalidatePath("/painel");return {ok:true,message:"Registro atualizado."};
}
