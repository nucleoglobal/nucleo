"use server";
import {authClient} from "../../../lib/auth/server";
import {isUuid,parseBRL} from "../../../lib/panel";
import {participants,percentageBps} from "../../../lib/finance";
import {revalidatePath} from "next/cache";
type Result={ok:boolean;message:string};
export async function mutateFinance(_previous:Result,form:FormData):Promise<Result>{
 const c=await authClient(),get=(key:string)=>String(form.get(key)??"").trim(),org=get("org"),op=get("op");
 if(!c||!isUuid(org))return {ok:false,message:"Acesso indisponível."};
 const {data:{user},error}=await c.auth.getUser();if(error||!user?.email_confirmed_at)return {ok:false,message:"Acesso indisponível."};
 const invalid={ok:false,message:"Confira os campos informados."};
 const id=get("id"),reason=get("reason");let result;
 if(op==="rule"){
  const name=get("name"),purpose=get("purpose"),origin=get("origin"),gross=get("gross_rate"),tax=percentageBps(get("tax")||"0"),expense=percentageBps(get("expense")||"0");
  const rates=participants.map(k=>percentageBps(get(k)||"0"));const gr=gross?percentageBps(gross):null;
  if(!name||name.length>120||!["sale","rent"].includes(purpose)||!["internal","external"].includes(origin)||(gross&&(!gr||gr>10000))||tax===null||expense===null||tax+expense>10000||rates.some(x=>x===null)||rates.reduce<number>((a,b)=>a+(b??0),0)>10000)return invalid;
  result=await c.rpc("nucleo_finance_rule_create",{p_org:org,p_name:name,p_purpose:purpose,p_origin:origin,p_gross_rate:gr,p_tax:tax,p_expense:expense,p_seller:rates[0],p_captor:rates[1],p_referrer:rates[2],p_manager:rates[3],p_director:rates[4]});
 }else if(op==="access"){
  const level=get("level");if(!isUuid(id)||!["none","view","manage"].includes(level))return invalid;
  result=await c.rpc("nucleo_finance_access_set",{p_org:org,p_member:id,p_level:level});
 }else if(op==="archive"){
  if(!isUuid(id))return invalid;result=await c.rpc("nucleo_finance_rule_archive",{p_org:org,p_rule:id});
 }else if(op==="approve"){
  const rule=get("rule"),rev=get("revision"),gross=parseBRL(get("gross"));
  if(!isUuid(id)||!isUuid(rule)||!/^\d+$/.test(rev)||!Number.isSafeInteger(Number(rev))||!gross||gross>999999999999)return invalid;
  const recipients:Record<string,string>={};
  for(const k of participants){const v=get("recipient_"+k);if(v){if(!isUuid(v))return invalid;recipients[k]=v;}}
  result=await c.rpc("nucleo_finance_approve",{p_org:org,p_deal:id,p_revision:Number(rev),p_rule:rule,p_gross:gross,p_recipients:recipients});
 }else if(op==="movement"){
  const request=get("request"),kind=get("kind"),allocation=get("allocation"),amount=parseBRL(get("amount")),date=get("date"),note=get("note");
  if(!isUuid(id)||!isUuid(request)||!["receipt","payment"].includes(kind)||(kind==="payment"?!isUuid(allocation):!!allocation)||!amount||amount>999999999999||!/^\d{4}-\d{2}-\d{2}$/.test(date)||note.length>500)return invalid;
  result=await c.rpc("nucleo_finance_movement",{p_org:org,p_entry:id,p_id:request,p_kind:kind,p_allocation:allocation||null,p_amount:amount,p_date:date,p_note:note});
 }else if(op==="reverse"||op==="void"){
  if(!isUuid(id)||reason.length<3||reason.length>500)return invalid;
  result=op==="reverse"?await c.rpc("nucleo_finance_reverse",{p_org:org,p_movement:id,p_reason:reason}):await c.rpc("nucleo_finance_void",{p_org:org,p_entry:id,p_reason:reason});
 }else return invalid;
 if(result.error)return {ok:false,message:"Não foi possível registrar. Confira as permissões, os valores, os saldos e a situação atual do negócio."};
 revalidatePath("/painel");return {ok:true,message:"Registro salvo com sucesso."};
}
