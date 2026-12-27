"use server";
import {authClient} from "../../lib/auth/server";
import {isUuid} from "../../lib/panel";
export async function directoryContact(_state:{ok:boolean;message:string},form:FormData){
 const get=(k:string)=>String(form.get(k)??"").trim(),org=get("org"),contact=get("contact"),purpose=get("purpose");
 if(!isUuid(org)||contact.length<3||contact.length>180||!["sale","rent"].includes(purpose)||get("consent")!=="on")return {ok:false,message:"Confira seu contato e autorize o envio."};
 const client=await authClient();if(!client)return {ok:false,message:"Entre na sua conta."};
 const u=await client.auth.getUser();if(!u.data.user?.email_confirmed_at)return {ok:false,message:"Entre com uma conta confirmada."};
 const r=await client.rpc("nucleo_directory_contact",{p_org:org,p_purpose:purpose,p_contact:contact,p_accept_contact:true});
 return r.error?{ok:false,message:"Não foi possível enviar. Confira seu cadastro ou tente novamente em instantes."}:{ok:true,message:"Solicitação registrada. O profissional entrará em contato com você."};
}
