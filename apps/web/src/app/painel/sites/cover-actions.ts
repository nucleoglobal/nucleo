"use server";
import {readFile} from "node:fs/promises";
import {join} from "node:path";
import {siteCoverPreset} from "../../../lib/site-cover-presets";
import {randomUUID} from "node:crypto";
import {createClient} from "@supabase/supabase-js";
import {authClient} from "../../../lib/auth/server";
import {authConfig} from "../../../lib/auth/config";
import {isUuid} from "../../../lib/panel";
import {sanitizePhoto,maxProcessedBytes} from "../../../lib/photo-processing";
import {sanitizeSiteLogo} from "../../../lib/site-logo-processing";
import type {SiteSnapshot} from "../../../lib/agency-sites";
type Result={ok?:boolean;message:string;snapshot?:SiteSnapshot};
async function changeSiteImage(org:string,revision:number,form:FormData,kind:"cover"|"logo"):Promise<Result>{
 const isLogo=kind==="logo",name=isLogo?"logo":"capa",bucket=isLogo?"nucleo-site-logos":"nucleo-site-covers",claimRpc=isLogo?"nucleo_site_logo_claim":"nucleo_site_cover_claim",setRpc=isLogo?"nucleo_site_logo_set":"nucleo_site_cover_set";
 const params=(id:string|null)=>isLogo?{p_org:org,p_revision:revision,p_logo:id}:{p_org:org,p_revision:revision,p_cover:id};

 if(!isUuid(org)||!Number.isSafeInteger(revision)||revision<1)return {message:"Salve o rascunho primeiro."};
 const c=await authClient();if(!c)return {message:"Entre novamente."};
 const {data:{user},error}=await c.auth.getUser();if(error||!user?.email_confirmed_at)return {message:"Entre novamente."};
 const access=await c.rpc("nucleo_site_snapshot",{p_org:org});if(access.error||!access.data)return {message:"Não foi possível carregar o rascunho. Tente novamente."};
 if(access.data.revision!==revision)return {message:"Rascunho atualizado. Confira a prévia e salve novamente.",snapshot:access.data as SiteSnapshot};
 const clear=form.get("clear")==="1";
 if(clear){
  const r=await c.rpc(setRpc,params(null));
  return r.error?{message:"Não foi possível alterar a "+name+"."}:{ok:true,message:isLogo?"Logo removida do rascunho.":"Capa automática restaurada no rascunho.",snapshot:r.data as SiteSnapshot};
 }
 const file=form.get(kind),presetId=form.get("preset"),preset=!isLogo?siteCoverPreset(presetId):null;
 if(presetId!==null&&!preset)return {message:"Escolha uma imagem da galeria."};
 if(!preset&&(!(file instanceof File)||file.size<1||file.size>maxProcessedBytes))return {message:"Selecione uma imagem JPG, PNG ou WebP de até 5 MB."};
 const cfg=authConfig(),key=process.env.SUPABASE_MEDIA_SERVICE_ROLE_KEY;
 if(!cfg||!key)return {message:"Não foi possível enviar a imagem agora. Tente novamente em instantes."};
 const claim=await c.rpc(claimRpc,{p_org:org,p_revision:revision});if(claim.error||claim.data!==true)return {message:"Aguarde alguns instantes antes de enviar outra imagem."};
 let bytes:Buffer;try{const raw=preset?await readFile(join(process.cwd(),"public","site-covers",preset.file)):new Uint8Array(await (file as File).arrayBuffer());if(raw.byteLength>maxProcessedBytes)throw new Error("Image too large");bytes=isLogo?await sanitizeSiteLogo(raw,form.get("logoTreatment")==="original"?"original":"auto"):await sanitizePhoto(raw);}catch{return {message:"Não foi possível abrir a imagem. Selecione outra fotografia."};}
 const id=randomUUID(),path=org+"/"+id+".webp";
 const service=createClient(cfg.url,key,{auth:{persistSession:false,autoRefreshToken:false}});
 const upload=await service.storage.from(bucket).upload(path,bytes,{contentType:"image/webp",upsert:false});
 if(upload.error)return {message:"Não foi possível enviar a imagem agora."};
 const r=await c.rpc(setRpc,params(id));
 if(r.error){if(r.error.code==="40001"||r.error.code==="42501")await service.storage.from(bucket).remove([path]);return {message:"Não foi possível atualizar a imagem. Atualize a página."};}
 return {ok:true,message:(isLogo?"Logo salva":"Capa salva")+" no rascunho. Publique para atualizar o site.",snapshot:r.data as SiteSnapshot};
}

export async function changeSiteCover(org:string,revision:number,form:FormData){return changeSiteImage(org,revision,form,"cover");}
export async function changeSiteLogo(org:string,revision:number,form:FormData){return changeSiteImage(org,revision,form,"logo");}
