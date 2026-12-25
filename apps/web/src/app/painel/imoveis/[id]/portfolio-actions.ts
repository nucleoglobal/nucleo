"use server";
import {redirect} from "next/navigation";
import {revalidatePath} from "next/cache";
import {authClient} from "../../../../lib/auth/server";
import {availabilityLabels,isUuid} from "../../../../lib/panel";
type State={message:string;success?:boolean};
export async function portfolioAction(_state:State,form:FormData):Promise<State>{
 const client=await authClient();if(!client)redirect("/entrar");
 const {data:{user},error}=await client.auth.getUser();if(error||!user?.email_confirmed_at)redirect("/entrar");
 const get=(key:string)=>String(form.get(key)??"").trim(),id=get("id"),kind=get("kind"),reason=get("reason");
 if(!isUuid(id)||reason.length<3||reason.length>500)return {message:"Informe um motivo válido."};
 let result;
 if(kind==="decision"){
  if(!isUuid(get("request"))||!["approve","reject"].includes(get("decision")))return {message:"Decisão inválida."};
  result=await client.rpc("nucleo_portfolio_decide",{p_request:get("request"),p_approve:get("decision")==="approve",p_reason:reason});
 }else{
  const revision=Number(get("revision"));if(!Number.isSafeInteger(revision)||revision<0)return {message:"Ficha desatualizada."};
  let payload:Record<string,unknown>;
  if(kind==="availability"){
   if(!Object.hasOwn(availabilityLabels,get("availability")))return {message:"Selecione uma situação."};payload={availability:get("availability")};
  }else if(kind==="assignment"){
   if(!isUuid(get("member_id")))return {message:"Selecione um responsável."};payload={member_id:get("member_id")};
  }else if(kind==="owner"){
   const name=get("owner_name"),phone=get("owner_phone"),email=get("owner_email");
   if(name.length>180||phone.length>40||email.length>254||(email&&!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)))return {message:"Confira os dados privados do proprietário."};
   payload={owner_name:name||null,owner_phone:phone||null,owner_email:email||null};
  }else if(kind==="terms"){
   const commission=get("commission"),exclusive=get("exclusive"),authorization=get("authorization");
   if(commission&&!/^\d{1,3}(?:[,.]\d{1,2})?$/.test(commission))return {message:"Informe a comissão em percentual."};
   const bps=commission?Math.round(Number(commission.replace(",","."))*100):null;
   if(bps!==null&&(bps<0||bps>10000))return {message:"Comissão inválida."};
   if(!["","yes","no"].includes(exclusive)||!["","pending","verbal","written","expired"].includes(authorization))return {message:"Confira a autorização."};
   if(get("exclusivity_until")&&exclusive!=="yes")return {message:"A validade da exclusividade exige a seleção Sim."};
   payload={acquisition_date:get("acquisition_date")||null,exclusive:exclusive===""?null:exclusive==="yes",authorization:authorization||null,commission_bps:bps,exclusivity_until:get("exclusivity_until")||null};
  }else return {message:"Operação indisponível."};
  result=await client.rpc("nucleo_portfolio_change",{p_listing:id,p_revision:revision,p_kind:kind,p_payload:payload,p_reason:reason});
 }
 if(result.error)return {message:"Não foi possível concluir. Confira a permissão, os dados e se existe uma solicitação pendente."};
 revalidatePath("/painel");revalidatePath("/painel/imoveis/"+id);revalidatePath("/explorar");revalidatePath("/");
 if(result.data==="pending")return {success:true,message:"Solicitação enviada ao responsável pela aprovação."};
 if(result.data==="stale")return {message:"A solicitação está desatualizada e não foi aplicada."};
 return {success:true,message:"Alteração registrada."};
}
