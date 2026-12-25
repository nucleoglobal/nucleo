"use server";
import {redirect} from "next/navigation";
import {authClient} from "../../lib/auth/server";
import {localOrigin} from "../../lib/auth/config";
import {isAccountKind,validRegistration} from "../../lib/auth/registration";

type State = {message:string;success?:boolean};
const unavailable = {message:"A autenticação local ainda não está configurada."};
const val = (data:FormData,key:string) => typeof data.get(key)==="string" ? String(data.get(key)) : "";

export async function login(_state:State,data:FormData):Promise<State> {
  const email=val(data,"email").trim(),password=val(data,"password");
  if (!email || email.length>254 || !password || password.length>128) return {message:"Confira seu e-mail e senha."};
  const client=await authClient();
  if (!client) return unavailable;
  const {error}=await client.auth.signInWithPassword({email,password});
  if(error) return {message:"Não foi possível entrar. Confira seus dados e a confirmação do e-mail."};
  redirect("/conta");
}
export async function signup(_state:State,data:FormData):Promise<State> {
  const email=val(data,"email").trim(),password=val(data,"password"),name=val(data,"name").trim(),kind=val(data,"kind"),org=val(data,"organization").trim();
  if (!validRegistration(name,kind,org) || !email || email.length>254 || password.length<12 || password.length>128 || password!==val(data,"confirm")) return {message:"Confira os dados e use uma senha de pelo menos 12 caracteres, repetida corretamente."};
  const client=await authClient();
  if(!client) return unavailable;
  const {error,data:result}=await client.auth.signUp({email,password,options:{data:{display_name:name,account_preference:kind,organization_preference:org},emailRedirectTo:localOrigin+"/auth/callback"}});
  if(error) return {message:"Não foi possível iniciar o cadastro. Confira os campos ou tente novamente mais tarde."};
  if(result.session) redirect("/conta");
  return {success:true,message:"Se o cadastro puder ser concluído, você receberá um link. Neste ambiente local, abra a caixa de teste de e-mails e confirme no mesmo navegador."};
}
export async function completeRegistration(_state:State,data:FormData):Promise<State> {
  const name=val(data,"name").trim(),kind=val(data,"kind"),org=val(data,"organization").trim();
  if(!isAccountKind(kind)||!validRegistration(name,kind,org)) return {message:"Confira os dados do perfil."};
  const client=await authClient();
  if(!client) return unavailable;
  const {data:{user},error}=await client.auth.getUser();
  if(error||!user||!user.email_confirmed_at) redirect("/entrar");
  const result=await client.rpc("nucleo_complete_registration",{p_name:name,p_kind:kind,p_org_name:kind==="company"?org:null});
  if(result.error) return {message:"Não foi possível concluir o perfil. Confira a configuração do banco e tente novamente."};
  redirect("/conta");
}
export async function logout() {
  const client=await authClient();
  if(client) {
    const {error}=await client.auth.signOut({scope:"local"});
    if(error) redirect("/conta?saida=erro");
  }
  redirect("/entrar");
}
