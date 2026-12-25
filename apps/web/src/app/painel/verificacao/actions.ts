"use server";
import {redirect} from "next/navigation";
import {revalidatePath} from "next/cache";
import {authClient} from "../../../lib/auth/server";
import {isUuid} from "../../../lib/panel";
import {states} from "../../../lib/intake";
import {normalizeCnpj,validCreci} from "../../../lib/verification";
type State={message:string;success?:boolean};
const val=(form:FormData,name:string)=>String(form.get(name)??"").trim();
export async function verificationAction(_state:State,form:FormData):Promise<State>{
 const client=await authClient();if(!client)redirect("/entrar");
 const {data:{user},error}=await client.auth.getUser();if(error||!user?.email_confirmed_at)redirect("/entrar");
 const op=val(form,"op"),id=val(form,"id");
 if(!isUuid(id))return {message:"Identificador inválido."};
 let rpc:string,args:Record<string,unknown>;
 if(op==="submit"){
  const creci=val(form,"creci"),uf=val(form,"uf"),cnpj=val(form,"cnpj"),normalized=cnpj?normalizeCnpj(cnpj):null;
  if(!validCreci(creci)||!states.some(s=>s===uf)||(cnpj&&!normalized))return {message:"Confira o formato do CRECI, UF e CNPJ."};
  rpc="nucleo_submit_verification";args={p_org:id,p_creci:creci,p_uf:uf,p_cnpj:normalized};
 }else if(op==="review"){
  const decision=val(form,"decision"),source=val(form,"source"),note=val(form,"note");
  if(!["verified","rejected","revoked"].includes(decision)||source.length<3||source.length>500||note.length<3||note.length>1000||val(form,"confirmed")!=="yes")return {message:"Registre a fonte consultada, o fundamento e confirme a conferência."};
  rpc="nucleo_review_verification";args={p_id:id,p_decision:decision,p_source:source,p_note:note};
 }else if(op==="release"){
  rpc="nucleo_request_release";args={p_listing:id};
 }else if(op==="decide"){
  const decision=val(form,"decision"),reason=val(form,"reason");
  if(!["approve","reject"].includes(decision)||reason.length<3||reason.length>500)return {message:"Confira a decisão e seu fundamento."};
  rpc="nucleo_decide_release";args={p_id:id,p_approve:decision==="approve",p_reason:reason};
 }else return {message:"Operação indisponível."};
 const result=await client.rpc(rpc,args);
 if(result.error)return {message:"Não foi possível concluir. Confira a autorização, os dados e se a solicitação ainda está válida."};
 revalidatePath("/painel");revalidatePath("/painel/verificacao");revalidatePath("/painel/imoveis/[id]","page");revalidatePath("/admin");
 if(result.data==="stale")return {message:"A solicitação ficou desatualizada. Nenhum anúncio foi liberado."};
 if(result.data==="ready")return {success:true,message:"Liberação registrada. O anúncio está pronto para publicação quando o catálogo real for conectado."};
 if(result.data==="pending_internal")return {success:true,message:"Solicitação encaminhada para aprovação interna."};
 return {success:true,message:op==="submit"?"Solicitação de verificação registrada. O preenchimento não valida o CRECI.":"Decisão registrada."};
}
