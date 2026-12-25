"use server";
import {redirect} from "next/navigation";
import {revalidatePath} from "next/cache";
import {authClient} from "../../../lib/auth/server";
import {isUuid,roleLabels} from "../../../lib/panel";
type State={message:string;success?:boolean};
export async function invitationAction(_state:State,form:FormData):Promise<State>{
 const client=await authClient();if(!client)redirect("/entrar");
 const {data:{user},error}=await client.auth.getUser();if(error||!user?.email_confirmed_at)redirect("/entrar");
 const op=String(form.get("op")??""),org=String(form.get("org")??""),id=String(form.get("id")??"");
 if(op==="accept"){
   if(!isUuid(id))return {message:"Convite inválido."};
   const result=await client.rpc("nucleo_accept_invitation",{p_id:id});
   if(result.error||!isUuid(result.data))return {message:"Convite indisponível. Verifique a conta, validade e vínculo anterior."};
   revalidatePath("/conta");revalidatePath("/painel");redirect("/painel?org="+result.data);
 }
 if(!isUuid(org))return {message:"Organização inválida."};
 if(op==="invite"){
   const email=String(form.get("email")??"").trim().toLowerCase(),role=String(form.get("role")??"");
   if(email.length>254||!/^\S+@[^\s@]+\.[^\s@]+$/.test(email)||role==="owner"||!Object.hasOwn(roleLabels,role))return {message:"Confira o e-mail e cargo."};
   const result=await client.rpc("nucleo_invite_member",{p_org:org,p_email:email,p_role:role});
   if(result.error)return {message:"Não foi possível criar o convite. Confira se já existe um convite ou vínculo."};
 }else if(op==="revoke"){
   if(!isUuid(id))return {message:"Convite inválido."};
   const result=await client.rpc("nucleo_revoke_invitation",{p_org:org,p_id:id});
   if(result.error)return {message:"Convite indisponível."};
 }else return {message:"Operação indisponível."};
 revalidatePath("/painel/convites");revalidatePath("/conta");
 return {success:true,message:op==="invite"?"Convite criado. Oriente a pessoa a acessar sua conta Núcleo com esse e-mail. Nenhum e-mail foi enviado automaticamente.":"Convite cancelado."};
}
