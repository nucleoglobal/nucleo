"use server";
import {authClient} from "../../../lib/auth/server";
import {isUuid} from "../../../lib/panel";
export async function submitInterest(_state:{ok:boolean;message:string},f:FormData){
 const get=(k:string)=>String(f.get(k)??"").trim(),group=get("group"),org=get("org"),purpose=get("purpose"),contact=get("contact");
 if(!isUuid(group)||!isUuid(org)||!["sale","rent"].includes(purpose)||contact.length<3||contact.length>180||get("consent")!=="on")return {ok:false,message:"Informe seu contato e confirme o compartilhamento."};
 const c=await authClient();if(!c)return {ok:false,message:"Entre na sua conta para enviar seu interesse."};
 const {data:{user},error}=await c.auth.getUser();if(error||!user?.email_confirmed_at)return {ok:false,message:"Entre com uma conta confirmada para enviar seu interesse."};
 const r=await c.rpc("nucleo_crm_portal_interest",{p_group:group,p_org:org,p_purpose:purpose,p_contact:contact,p_accept_contact:true});
 if(r.error)return {ok:false,message:"Não foi possível enviar. Confira se seu perfil está completo e a oferta permanece disponível."};
 return {ok:true,message:"Seu interesse foi registrado para esta imobiliária."};
}
