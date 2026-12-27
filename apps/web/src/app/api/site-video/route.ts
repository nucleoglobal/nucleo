import {readFile,stat} from "node:fs/promises";
import {join} from "node:path";
import {siteVideoPresets,siteVideoPreset} from "../../../lib/site-video-presets";
import {randomUUID} from "node:crypto";
import {createClient} from "@supabase/supabase-js";
import {authClient} from "../../../lib/auth/server";
import {authConfig} from "../../../lib/auth/config";
import {isUuid} from "../../../lib/panel";
import {maxSiteVideoBytes,validateSiteVideo} from "../../../lib/site-video";
export const dynamic="force-dynamic";export const runtime="nodejs";
const result=(message:string,status=400)=>Response.json({message},{status,headers:{"Cache-Control":"private, no-store"}});
async function boundedBody(req:Request){const length=req.headers.get("content-length");if(length&&Number(length)>maxSiteVideoBytes)throw Error("Too large");const reader=req.body?.getReader();if(!reader)throw Error("Missing body");const chunks:Uint8Array[]=[];let size=0;try{while(true){const {done,value}=await reader.read();if(done)break;if(!value)continue;size+=value.byteLength;if(size>maxSiteVideoBytes)throw Error("Too large");chunks.push(value);}return Buffer.concat(chunks,size);}finally{await reader.cancel().catch(()=>{});}}
const presetPath=(id:string)=>join(process.cwd(),"public","site-videos",id+".mp4");
export async function GET(){
 const presets=await Promise.all(siteVideoPresets.map(async p=>{try{const file=await stat(presetPath(p.id));return file.isFile()&&file.size>0&&file.size<=maxSiteVideoBytes?p:null;}catch{return null;}}));
 return Response.json({presets:presets.filter(Boolean)},{headers:{"Cache-Control":"private, no-store"}});
}
export async function POST(req:Request){
 const url=new URL(req.url);if(req.headers.get("origin")!==url.origin)return result("Solicitação não autorizada.",403);
 const org=url.searchParams.get("org")??"",revision=Number(url.searchParams.get("revision")),clear=url.searchParams.get("clear")==="1";if(!isUuid(org)||!Number.isSafeInteger(revision)||revision<1)return result("Salve o rascunho primeiro.");
 const c=await authClient();if(!c)return result("Entre novamente.",401);const {data:{user},error}=await c.auth.getUser();if(error||!user?.email_confirmed_at)return result("Entre novamente.",401);
 const access=await c.rpc("nucleo_site_snapshot",{p_org:org});if(access.error||!access.data)return result("Não autorizado.",403);if(access.data.revision!==revision)return Response.json({message:"Rascunho atualizado. Confira e tente novamente.",snapshot:access.data},{status:409});
 if(clear){const r=await c.rpc("nucleo_site_video_set",{p_org:org,p_revision:revision,p_video:null});return r.error?result("Não foi possível restaurar a imagem.") :Response.json({ok:true,message:"Imagem restaurada no rascunho.",snapshot:r.data});}
 const cfg=authConfig(),key=process.env.SUPABASE_MEDIA_SERVICE_ROLE_KEY;if(!cfg||!key)return result("Não foi possível enviar o vídeo agora.",503);
 const presetId=url.searchParams.get("preset"),preset=siteVideoPreset(presetId);if(presetId&&!preset)return result("Vídeo indisponível.");
 if(!preset&&req.headers.get("content-type")!=="video/mp4")return result("Selecione um vídeo MP4 (H.264).");
 const claim=await c.rpc("nucleo_site_video_claim",{p_org:org,p_revision:revision});if(claim.error||claim.data!==true)return result("Aguarde alguns instantes antes de reenviar.",429);
 let data:Buffer;try{if(preset){const path=presetPath(preset.id),file=await stat(path);if(!file.isFile()||file.size>maxSiteVideoBytes)throw Error("Invalid preset");data=await readFile(path);}else data=await boundedBody(req);validateSiteVideo(data);}catch{return result("Envie um vídeo MP4 (H.264) de até 60 segundos e 25 MB.");}
 const id=randomUUID(),path=org+"/"+id+".mp4",service=createClient(cfg.url,key,{auth:{persistSession:false,autoRefreshToken:false}});
 const uploaded=await service.storage.from("nucleo-site-videos").upload(path,data,{contentType:"video/mp4",upsert:false});if(uploaded.error)return result("Não foi possível enviar o vídeo agora.",503);
 const saved=await c.rpc("nucleo_site_video_set",{p_org:org,p_revision:revision,p_video:id});if(saved.error){if(saved.error.code==="40001"||saved.error.code==="42501")await service.storage.from("nucleo-site-videos").remove([path]);return result("Não foi possível salvar o vídeo. Atualize o painel.",409);}
 return Response.json({ok:true,message:"Vídeo salvo no rascunho. Publique para atualizar o site.",snapshot:saved.data});
}
