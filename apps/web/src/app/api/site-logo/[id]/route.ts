import {createClient} from "@supabase/supabase-js";
import {authClient} from "../../../../lib/auth/server";
import {authConfig} from "../../../../lib/auth/config";
import {isUuid} from "../../../../lib/panel";
import {maxProcessedBytes} from "../../../../lib/photo-processing";
import {sanitizeSiteLogo} from "../../../../lib/site-logo-processing";
export const dynamic="force-dynamic";
export const runtime="nodejs";
const headers={"Cache-Control":"private, no-store","X-Content-Type-Options":"nosniff","Content-Security-Policy":"default-src 'none'; sandbox"};
const missing=()=>new Response(null,{status:404,headers});
export async function GET(_req:Request,{params}:{params:Promise<{id:string}>}){
 const {id}=await params,cfg=authConfig(),key=process.env.SUPABASE_MEDIA_SERVICE_ROLE_KEY;
 if(!isUuid(id)||!cfg||!key)return missing();
 const service=createClient(cfg.url,key,{auth:{persistSession:false,autoRefreshToken:false}});
 let c=service,rpc="nucleo_site_logo_public_path";
 try{
  let path=await c.rpc(rpc,{p_logo:id});
  if(!path.data||path.error){
   const signed=await authClient();if(!signed)return missing();const {data:{user},error}=await signed.auth.getUser();if(error||!user?.email_confirmed_at)return missing();
   c=signed;rpc="nucleo_site_logo_draft_path";path=await c.rpc(rpc,{p_logo:id});
  }
  if(path.error||typeof path.data!=="string"||!new RegExp("^[0-9a-f-]{36}/"+id+"\\.webp$").test(path.data))return missing();
  const file=await service.storage.from("nucleo-site-logos").download(path.data);if(file.error||!file.data||file.data.size>maxProcessedBytes)return missing();
  const bytes=await sanitizeSiteLogo(new Uint8Array(await file.data.arrayBuffer()),"display");
  const current=await c.rpc(rpc,{p_logo:id});if(current.error||current.data!==path.data)return missing();
  return new Response(new Uint8Array(bytes),{headers:{...headers,"Content-Type":"image/webp","Content-Disposition":"inline"}});
 }catch{return missing();}
}
