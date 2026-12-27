"use server";
import {Resolver} from "node:dns/promises";
import {createClient} from "@supabase/supabase-js";
import {authClient} from "../../../lib/auth/server";
import {authConfig} from "../../../lib/auth/config";
import {isUuid} from "../../../lib/panel";
import {validDomain,domainHostname,verificationRecord,hasDomainProof,isPlatformHost,type SiteDomain} from "../../../lib/site-domains";
type Result={ok?:boolean;message:string;domain?:SiteDomain|null;dnsTarget?:string};
function routingTarget(){const target=domainHostname(process.env.NUCLEO_SITE_CNAME_TARGET??"");return validDomain(target)?target:undefined;}
async function signedIn(){
 const c=await authClient();if(!c)return null;
 const {data:{user},error}=await c.auth.getUser();return error||!user?.email_confirmed_at?null:{c,user};
}
export async function loadDomain(org:string):Promise<Result>{
 if(!isUuid(org))return {message:"Organização inválida."};
 const auth=await signedIn();if(!auth)return {message:"Entre novamente."};
 const r=await auth.c.rpc("nucleo_site_domain_snapshot",{p_org:org});
 return r.error?{message:"Não foi possível consultar o domínio. Tente novamente em instantes."}:{ok:true,message:"",domain:r.data as SiteDomain|null,dnsTarget:routingTarget()};
}
export async function connectDomain(org:string,raw:string):Promise<Result>{
 if(!isUuid(org)||typeof raw!=="string")return {message:"Dados inválidos."};
 const host=domainHostname(raw);
 const platforms=(process.env.NUCLEO_PLATFORM_HOSTS??"").split(",").map(domainHostname).filter(Boolean);
 if(!validDomain(host)||isPlatformHost(host,platforms))return {message:"Informe um domínio público próprio, sem https://, caminhos ou portas."};
 const auth=await signedIn();if(!auth)return {message:"Entre novamente."};
 const r=await auth.c.rpc("nucleo_site_domain_connect",{p_org:org,p_host:host});
 if(r.error)return {message:r.error.code==="23505"?"Domínio já vinculado. Se for seu, contate o suporte.":"Não foi possível cadastrar o domínio."};
 return {ok:true,message:"Adicione o registro TXT no gerenciador de DNS.",domain:r.data as SiteDomain,dnsTarget:routingTarget()};
}
export async function verifyDomain(org:string):Promise<Result>{
 if(!isUuid(org))return {message:"Organização inválida."};
 const auth=await signedIn();const cfg=authConfig();const secret=process.env.SUPABASE_DOMAIN_SERVICE_ROLE_KEY;
 if(!auth)return {message:"Entre novamente."};
 if(!cfg||!secret)return {message:"Não foi possível verificar o domínio agora. Tente novamente em instantes."};
 const claim=await auth.c.rpc("nucleo_site_domain_claim_check",{p_org:org});
 if(claim.error||!claim.data)return {message:"Aguarde um minuto entre verificações e confira seu acesso."};
 const d=claim.data as SiteDomain;if(!validDomain(d.hostname)||!isUuid(d.challenge))return {message:"Domínio inválido."};
 try{
  const resolver=new Resolver({timeout:3000,tries:2});
  const records=await resolver.resolveTxt(verificationRecord(d.hostname));
  if(!hasDomainProof(records,d.challenge))return {message:"Código TXT não encontrado. Confira o registro e aguarde a propagação."};
 }catch{return {message:"Não encontramos o código TXT. Confira o DNS e tente novamente após a propagação."};}
 const service=createClient(cfg.url,secret,{auth:{persistSession:false,autoRefreshToken:false}});
 const r=await service.rpc("nucleo_site_domain_verified",{p_org:org,p_actor:auth.user.id,p_host:d.hostname,p_challenge:d.challenge});
 if(r.error||r.data!==true)return {message:r.error?.code==="23505"?"Domínio já vinculado a outra organização. Contate o suporte.":"Não foi possível concluir. Confira se o domínio foi alterado."};
 const check=await loadDomain(org);return {...check,message:check.ok?"Propriedade confirmada. A ativação do endereço e HTTPS depende do encaminhamento de DNS e da hospedagem.":check.message};
}
export async function disconnectDomain(org:string):Promise<Result>{
 if(!isUuid(org))return {message:"Organização inválida."};
 const auth=await signedIn();if(!auth)return {message:"Entre novamente."};
 const r=await auth.c.rpc("nucleo_site_domain_disconnect",{p_org:org});
 return r.error?{message:"Não foi possível desconectar."}:{ok:true,message:"Domínio desvinculado.",domain:null};
}
