"use server";
import {authClient} from "../../lib/auth/server";
import {isUuid} from "../../lib/panel";
import {reputationReasons} from "../../lib/reputation";
import {revalidatePath} from "next/cache";
export type ReputationAction={ok:boolean;message:string};
export async function mutateReputation(_:ReputationAction,f:FormData):Promise<ReputationAction>{
 const get=(k:string)=>String(f.get(k)??"").trim(),op=get("op"),id=get("id"),member=get("member"),comment=get("comment");
 const client=await authClient();if(!client)return {ok:false,message:"Entre na sua conta para continuar."};
 const {data:{user},error}=await client.auth.getUser();if(error||!user?.email_confirmed_at)return {ok:false,message:"Entre com uma conta confirmada para continuar."};
 if(!isUuid(id))return {ok:false,message:"Avaliação indisponível."};
 let result;
 if(op==="review"&&(!member||isUuid(member))&&/^[1-5]$/.test(get("rating"))&&comment.length<=1500)
  result=await client.rpc("nucleo_reputation_submit",{p_lead:id,p_member:member||null,p_rating:Number(get("rating")),p_comment:comment});
 else if(op==="report"&&Object.hasOwn(reputationReasons,get("reason")))result=await client.rpc("nucleo_reputation_report",{p_id:id,p_reason:get("reason")});
 else if(op==="withdraw"&&get("confirmed")==="on")result=await client.rpc("nucleo_reputation_withdraw",{p_id:id});
 else if(op==="reply"&&comment.length>=3&&comment.length<=1000)result=await client.rpc("nucleo_reputation_reply",{p_id:id,p_response:comment});
 else return {ok:false,message:"Confira os campos informados."};
 if(result.error)return {ok:false,message:result.error.code==="23505"?"Você já avaliou este profissional ou imobiliária.":result.error.code==="22023"?"Confira o texto. Não inclua telefone, e-mail, links ou dados pessoais.":result.error.code==="54000"?"Limite diário atingido. Tente amanhã.":"Esta ação não está disponível para sua conta."};
 revalidatePath("/conta/reputacao");revalidatePath("/painel");revalidatePath("/reputacao/[org]","page");
 return {ok:true,message:op==="review"?"Avaliação registrada e encaminhada à moderação.":op==="report"?"Denúncia encaminhada ao Núcleo.":op==="reply"?"Resposta encaminhada à moderação.":"Avaliação retirada."};
}
