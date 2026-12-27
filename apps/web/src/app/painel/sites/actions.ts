"use server";
import {invokeFlow} from "../../../lib/flow-engine";
import {revalidatePath} from "next/cache";
import {authClient} from "../../../lib/auth/server";
import {isUuid} from "../../../lib/panel";
import {validSiteConfig,siteModels,type SiteConfig,type SiteSnapshot} from "../../../lib/agency-sites";
export type SiteFeedback={message:string;ok?:boolean;snapshot?:SiteSnapshot};
async function account(){
 const c=await authClient();if(!c)return null;const {data:{user},error}=await c.auth.getUser();return error||!user?.email_confirmed_at?null:c;
}
export async function saveSite(org:string,revision:number,config:SiteConfig,publish:boolean):Promise<SiteFeedback>{
 if(!isUuid(org)||!Number.isSafeInteger(revision)||revision<0||!validSiteConfig(config)||typeof publish!=="boolean")return {message:"Confira os dados e o endereço do site."};
 const c=await account();if(!c)return {message:"Entre novamente."};
 const r=await c.rpc("nucleo_site_save",{p_org:org,p_revision:revision,p_config:config,p_publish:publish});
 if(r.error)return {message:r.error.code==="23505"?"Esse endereço já está reservado. Escolha outro.":r.error.code==="40001"?"O site foi alterado em outra sessão. Recarregue o painel antes de salvar.":r.error.code==="42501"?"A operação exige autorização e, para publicar, imobiliária verificada.":"Não foi possível salvar o site. Confira os dados e tente novamente."};
 revalidatePath("/painel");return {ok:true,message:publish?"Site publicado. O catálogo acompanha a carteira pública da imobiliária.":"Rascunho salvo. A versão pública não foi alterada.",snapshot:r.data as SiteSnapshot};
}
export async function unpublishSite(org:string,revision:number):Promise<SiteFeedback>{
 if(!isUuid(org)||!Number.isSafeInteger(revision)||revision<1)return {message:"Site inválido."};
 const c=await account();if(!c)return {message:"Entre novamente."};
 const r=await c.rpc("nucleo_site_unpublish",{p_org:org,p_revision:revision});
 if(r.error)return {message:"Não foi possível retirar o site. Recarregue e confira as permissões."};
 revalidatePath("/painel");return {ok:true,message:"Site retirado do ar. Seu endereço continua reservado.",snapshot:r.data as SiteSnapshot};
}
export async function proposeSite(org:string,prompt:string,current:SiteConfig):Promise<{message:string;config?:SiteConfig}>{
 if(!isUuid(org)||typeof prompt!=="string"||prompt.trim().length<3||prompt.length>1500||!validSiteConfig(current))return {message:"Preencha os dados do site e descreva o que deseja (até 1.500 caracteres)."};
 const c=await account();if(!c)return {message:"Entre novamente."};
 const access=await c.rpc("nucleo_integration_can_manage",{p_org:org});if(access.error||access.data!==true)return {message:"Acesso não autorizado."};
 const {data:{user},error}=await c.auth.getUser();if(error||!user?.email_confirmed_at)return {message:"Entre novamente."};
 const result=await invokeFlow({feature:"sites",org,actor:user.id,team:null,instructions:"Você é Flow, assistente de criação de sites imobiliários. Proponha um modelo dentre os seis, título em português de 3 a 120 caracteres e subtítulo de 3 a 240 caracteres. A cor hexadecimal #RRGGBB determina toda a paleta do site (fundos, superfícies, textos e botões); use a cor solicitada e deixe vazia somente se o usuário pedir o padrão. Respeite a disposição dos elementos, use a descrição dos seis modelos e preserve os campos atuais que não foram solicitados. Não inclua quebras de linha nos textos. Preserve preço, identidade e realidade da organização: nunca invente credenciais, números, garantia, imóveis ou história. Não gere HTML, CSS ou JavaScript, apenas o schema. Nenhuma publicação ou gravação está autorizada. A proposta será revisada pelo usuário.",
 input:{request:prompt,layout:current.model,title:current.title,subtitle:current.subtitle,accent:current.accent,models:siteModels},
 schemaName:"site_proposal",schema:{type:"object",additionalProperties:false,required:["model","title","subtitle","accent","message"],properties:{model:{type:"string",enum:Object.keys(siteModels)},title:{type:"string"},subtitle:{type:"string"},accent:{type:"string"},message:{type:"string"}}},
 validate:(value:unknown):{message:string;config:SiteConfig}|null=>{
  if(!value||typeof value!=="object")return null;
  const p=value as Partial<SiteConfig>&{message?:unknown};const clean=(v:unknown)=>typeof v==="string"?v.replace(/\s+/g," ").trim():v;const config={...current,model:p.model,title:clean(p.title),subtitle:clean(p.subtitle),accent:typeof p.accent==="string"?p.accent.trim().toLowerCase():p.accent};
  if(!validSiteConfig(config)||typeof p.message!=="string")return null;
  return {message:p.message.slice(0,500),config};
 }});
 return result.ok?result.value:{message:result.message};
}
