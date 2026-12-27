"use server";
import {redirect} from "next/navigation";
import {cookies} from "next/headers";
import {recoveryCookie,validRecoveryProof,recoveryConfigured} from "../../lib/auth/recovery";
import {authClient} from "../../lib/auth/server";
import {platformOrigin,authReturnTarget} from "../../lib/auth/config";
import {isAccountKind,validRegistration} from "../../lib/auth/registration";

type State = {message:string;success?:boolean};
const unavailable = {message:"Não foi possível continuar agora. Tente novamente em instantes."};
const val = (data:FormData,key:string) => typeof data.get(key)==="string" ? String(data.get(key)) : "";

export async function login(_state:State,data:FormData):Promise<State> {
  const email=val(data,"email").trim(),password=val(data,"password");
  if (!email || email.length>254 || !password || password.length>128) return {message:"Confira seu e-mail e senha."};
  const client=await authClient();
  if (!client) return unavailable;
  const {error}=await client.auth.signInWithPassword({email,password});
  if(error) return {message:"Não foi possível entrar. Confira seus dados e a confirmação do e-mail."};
  redirect("/"+(authReturnTarget(val(data,"next"))??"conta"));
}
export async function signup(_state:State,data:FormData):Promise<State> {
  const email=val(data,"email").trim(),password=val(data,"password"),name=val(data,"name").trim(),kind=val(data,"kind"),org=val(data,"organization").trim();
  if (!validRegistration(name,kind,org) || !email || email.length>254 || password.length<12 || password.length>128 || password!==val(data,"confirm")) return {message:"Confira os dados e use uma senha de pelo menos 12 caracteres, repetida corretamente."};
  const client=await authClient(),origin=platformOrigin();
  if(!client||!origin) return unavailable;
  const {error,data:result}=await client.auth.signUp({email,password,options:{data:{display_name:name,account_preference:kind,organization_preference:org},emailRedirectTo:origin+"/auth/callback"+(authReturnTarget(val(data,"next"))?"?next="+encodeURIComponent(val(data,"next")):"")}});
  if(error) return {message:"Não foi possível iniciar o cadastro. Confira os campos ou tente novamente mais tarde."};
  if(result.session) redirect("/"+(authReturnTarget(val(data,"next"))??"conta"));
  return {success:true,message:"Se o cadastro puder ser concluído, você receberá um link para confirmar seu e-mail. Abra-o no mesmo navegador."};
}
export async function completeRegistration(_state:State,data:FormData):Promise<State> {
  const name=val(data,"name").trim(),kind=val(data,"kind"),org=val(data,"organization").trim();
  if(!isAccountKind(kind)||!validRegistration(name,kind,org)) return {message:"Confira os dados do perfil."};
  const client=await authClient();
  if(!client) return unavailable;
  const {data:{user},error}=await client.auth.getUser();
  if(error||!user||!user.email_confirmed_at) redirect("/entrar");
  const result=await client.rpc("nucleo_complete_registration",{p_name:name,p_kind:kind,p_org_name:kind==="company"?org:null});
  if(result.error) return {message:"Não foi possível concluir o perfil. Tente novamente em instantes."};
  redirect("/"+(authReturnTarget(val(data,"next"))??"conta"));
}
export async function logout() {
  const client=await authClient();
  if(client) {
    const {error}=await client.auth.signOut({scope:"local"});
    if(error) redirect("/conta?saida=erro");
  }
  redirect("/entrar");
}

export async function requestPasswordRecovery(_state:State,data:FormData):Promise<State>{
 const email=val(data,"email").trim(),origin=platformOrigin();
 if(!email||email.length>254||!email.includes("@"))return {message:"Informe um e-mail válido."};
 const client=await authClient();if(!client||!origin||!recoveryConfigured())return unavailable;
 // Identical response for existing and unknown accounts.
 await client.auth.resetPasswordForEmail(email,{redirectTo:origin+"/auth/callback"});
 return {success:true,message:"Se o e-mail estiver cadastrado, você receberá um link para redefinir sua senha."};
}
export async function resetPassword(_state:State,data:FormData):Promise<State>{
 const password=val(data,"password"),confirm=val(data,"confirm");
 if(password.length<12||password.length>128||password!==confirm)return {message:"Use pelo menos 12 caracteres e confirme a nova senha."};
 const client=await authClient();if(!client)return unavailable;
 const {data:{user},error}=await client.auth.getUser();
 if(error||!user?.email_confirmed_at)return {message:"O link expirou. Solicite uma nova recuperação."};
 const jar=await cookies(),session=(await client.auth.getSession()).data.session;
 if(!validRecoveryProof(jar.get(recoveryCookie)?.value,session?.access_token))return {message:"O link expirou. Solicite uma nova recuperação."};
 const changed=await client.auth.updateUser({password});
 if(changed.error)return {message:"Não foi possível redefinir a senha. Solicite um novo link ou escolha outra senha."};
 jar.set(recoveryCookie,"",{path:"/redefinir-senha",maxAge:0,httpOnly:true});
 await client.auth.signOut({scope:"global"});
 redirect("/entrar?senha=alterada");
}
