"use server";
import {redirect} from "next/navigation";
import {revalidatePath} from "next/cache";
import {controlClient,getControlIdentity} from "../lib/auth";
export type State={message:string;success?:boolean;enrollment?:{id:string;qr:string;secret:string}};
const val=(form:FormData,key:string)=>String(form.get(key)??"").trim();
const fail={message:"Acesso indisponível. Confira a conta administrativa e a configuração local."};
export async function login(_state:State,form:FormData):Promise<State>{
 const email=val(form,"email"),password=String(form.get("password")??"");
 if(!email||email.length>254||!password||password.length>128)return fail;
 const client=await controlClient();if(!client)return fail;
 const {error}=await client.auth.signInWithPassword({email,password});if(error)return fail;
 const identity=await getControlIdentity(client);
 if(!identity){await client.auth.signOut({scope:"local"});return fail;}
 redirect(identity.aal==="aal2"?"/dashboard":"/mfa");
}
export async function enroll(_state:State):Promise<State>{
 const client=await controlClient();if(!client)return fail;
 const identity=await getControlIdentity(client);if(!identity)redirect("/entrar");
 const factors=await client.auth.mfa.listFactors();
 if(factors.error||factors.data.all.some(f=>f.status==="verified"))return {message:"Use o autenticador já cadastrado. A inclusão de outro fator está bloqueada neste fluxo."};
 // Remove abandoned unverified enrollments before creating a new one.
 for(const f of factors.data.all.filter(f=>f.factor_type==="totp"&&f.status==="unverified")){
  const abandoned=await client.auth.mfa.unenroll({factorId:f.id});
  if(abandoned.error)return {message:"Não foi possível reiniciar o cadastro do autenticador. Tente novamente."};
 }
 const result=await client.auth.mfa.enroll({factorType:"totp",friendlyName:"Núcleo Control"});
 if(result.error||!result.data)return {message:"Não foi possível configurar o autenticador. Confira se MFA TOTP está habilitado."};
 return {message:"Adicione este autenticador e informe o código gerado.",enrollment:{id:result.data.id,qr:result.data.totp.qr_code,secret:result.data.totp.secret}};
}
export async function verify(previous:State,form:FormData):Promise<State>{
 const factorId=val(form,"factor"),code=val(form,"code");
 const failed={message:"Código inválido ou expirado. Tente novamente.",enrollment:previous.enrollment};
 if(!/^[0-9]{6}$/.test(code)||!/^[0-9a-f-]{36}$/i.test(factorId))return failed;
 const client=await controlClient();if(!client)return fail;
 const identity=await getControlIdentity(client);if(!identity)redirect("/entrar");
 const factors=await client.auth.mfa.listFactors();
 if(factors.error||!factors.data.all.some(f=>f.id===factorId&&f.factor_type==="totp"))return failed;
 // With an existing verified factor, prohibit verifying an unverified replacement at AAL1.
 if(identity.aal!=="aal2"&&factors.data.all.some(f=>f.status==="verified")&&!factors.data.all.some(f=>f.id===factorId&&f.status==="verified"))return failed;
 const result=await client.auth.mfa.challengeAndVerify({factorId,code});
 if(result.error)return failed;
 redirect("/dashboard");
}
export async function logout(){
 const client=await controlClient();
 if(client)await client.auth.signOut({scope:"local"});
 redirect("/entrar");
}
export async function review(_state:State,form:FormData):Promise<State>{
 const client=await controlClient();if(!client)return fail;
 const identity=await getControlIdentity(client);if(!identity||identity.aal!=="aal2")redirect("/mfa");
 const id=val(form,"id"),decision=val(form,"decision"),source=val(form,"source"),note=val(form,"note");
 if(!/^[0-9a-f-]{36}$/i.test(id)||!["verified","rejected","revoked"].includes(decision)||source.length<3||source.length>500||note.length<3||note.length>1000||val(form,"confirmed")!=="yes")return {message:"Confira todos os dados da decisão."};
 const result=await client.rpc("nucleo_review_verification",{p_id:id,p_decision:decision,p_source:source,p_note:note});
 if(result.error)return {message:"Decisão indisponível. Confira os dados e a autorização."};
 revalidatePath("/dashboard");
 return {success:true,message:"Decisão registrada na auditoria."};
}
export async function moderateListing(_state:State,form:FormData):Promise<State>{
 const client=await controlClient();if(!client)return fail;
 const identity=await getControlIdentity(client);if(!identity||identity.aal!=="aal2")redirect("/mfa");
 const id=val(form,"id"),reason=val(form,"reason");
 if(!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id)||reason.length<3||reason.length>1000||val(form,"confirmed")!=="yes")return {message:"Informe o fundamento e confirme a retirada."};
 const result=await client.rpc("nucleo_control_moderate_listing",{p_listing:id,p_reason:reason});
 if(result.error)return {message:"Não foi possível retirar esta oferta. Confira a autorização e o estado do anúncio."};
 revalidatePath("/dashboard");
 return {success:true,message:"Oferta retirada do portal. O motivo foi registrado."};
}

export async function updateFlowPolicy(_state:State,form:FormData):Promise<State>{
 const c=await controlClient();if(!c)return fail;const identity=await getControlIdentity(c);
 if(identity?.role!=="founder"||identity.aal!=="aal2")return {message:"Acesso não autorizado."};
 const values=["revision","included","attempts"].map(k=>val(form,k));if(values.some(v=>!/^\d{1,12}$/.test(v)))return {message:"Confira os limites."};
 const [revision,included,attempts]=values.map(Number);
 if(!Number.isSafeInteger(revision)||revision<1||included>1000000||attempts>1000000)return {message:"Confira os limites."};
 const r=await c.rpc("nucleo_control_flow_policy",{p_revision:revision,p_enabled:val(form,"enabled")==="yes",p_included:included,p_attempts:attempts});
 if(r.error)return {message:"Não foi possível salvar a política. Atualize e tente novamente."};
 revalidatePath("/dashboard");return {message:"Política atualizada.",success:true};
}
export async function grantFlowCredits(_state:State,form:FormData):Promise<State>{
 const c=await controlClient();if(!c)return fail;const identity=await getControlIdentity(c);
 if(identity?.role!=="founder"||identity.aal!=="aal2")return {message:"Acesso não autorizado."};
 const org=val(form,"org"),raw=val(form,"credits"),reason=val(form,"reason"),credits=Number(raw);
 if(!/^[0-9a-f-]{36}$/.test(org)||!/^\d{1,7}$/.test(raw)||credits<1||credits>1000000||reason.length<3||reason.length>250)return {message:"Confira os dados."};
 const r=await c.rpc("nucleo_control_flow_grant",{p_org:org,p_credits:credits,p_reason:reason});
 if(r.error)return {message:"Não foi possível conceder os créditos."};revalidatePath("/dashboard");return {message:"Créditos concedidos.",success:true};
}

export async function updatePublicSearchPolicy(_state:State,form:FormData):Promise<State>{
 const c=await controlClient();if(!c)return fail;const identity=await getControlIdentity(c);
 if(identity?.role!=="founder"||identity.aal!=="aal2")return {message:"Acesso não autorizado."};
 const values=["revision","monthly","hourly","daily"].map(k=>val(form,k));if(values.some(v=>!/^\d{1,12}$/.test(v)))return {message:"Confira os limites."};
 const [revision,monthly,hourly,daily]=values.map(Number);
 if(!Number.isSafeInteger(revision)||revision<1||monthly>1000000||hourly>1000||daily>10000)return {message:"Confira os limites."};
 const r=await c.rpc("nucleo_control_search_policy",{p_revision:revision,p_enabled:val(form,"enabled")==="yes",p_monthly:monthly,p_hourly:hourly,p_daily:daily});
 if(r.error)return {message:"Não foi possível salvar a política. Atualize e tente novamente."};
 revalidatePath("/dashboard");return {message:"Política da busca atualizada.",success:true};
}
