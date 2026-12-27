import {createClient} from "@supabase/supabase-js";
import {authClient} from "../../../../lib/auth/server";
import {authConfig} from "../../../../lib/auth/config";
import {isUuid} from "../../../../lib/panel";
export const dynamic="force-dynamic";export const runtime="nodejs";
const headers={"Cache-Control":"private, no-store","X-Content-Type-Options":"nosniff","Content-Security-Policy":"default-src 'none'; sandbox"};
const missing=()=>new Response(null,{status:404,headers});
export async function GET(req:Request,{params}:{params:Promise<{id:string}>}){
 const {id}=await params,cfg=authConfig(),key=process.env.SUPABASE_MEDIA_SERVICE_ROLE_KEY;if(!isUuid(id)||!cfg||!key)return missing();
 const service=createClient(cfg.url,key,{auth:{persistSession:false,autoRefreshToken:false}});let c=service,rpc="nucleo_site_video_public_path";
 try{let path=await c.rpc(rpc,{p_video:id});if(!path.data||path.error){const signed=await authClient();if(!signed)return missing();const {data:{user},error}=await signed.auth.getUser();if(error||!user?.email_confirmed_at)return missing();c=signed;rpc="nucleo_site_video_draft_path";path=await c.rpc(rpc,{p_video:id});}
 if(path.error||typeof path.data!=="string"||!new RegExp("^[0-9a-f-]{36}/"+id+"\\.mp4$").test(path.data))return missing();
 // Range streaming from storage; do not expose the service key or a reusable signed URL.
 const signed=await service.storage.from("nucleo-site-videos").createSignedUrl(path.data,60);if(signed.error||!signed.data)return missing();
 const current=await c.rpc(rpc,{p_video:id});if(current.error||current.data!==path.data)return missing();const range=req.headers.get("range");if(range&&!/^bytes=(?:\d+-\d*|-\d+)$/.test(range))return new Response(null,{status:416,headers});
 const upstream=await fetch(signed.data.signedUrl,{headers:range?{Range:range}:{},cache:"no-store",signal:req.signal});if(![200,206,416].includes(upstream.status))return missing();
 const responseHeaders=new Headers({...headers,"Content-Type":"video/mp4","Accept-Ranges":"bytes"});for(const field of ["Content-Length","Content-Range"]){const value=upstream.headers.get(field);if(value)responseHeaders.set(field,value);}return new Response(upstream.body,{status:upstream.status,headers:responseHeaders});
 }catch{return missing();}
}
