import {createClient} from "@supabase/supabase-js";
import {sanitizePhoto,maxProcessedBytes} from "../../../../lib/photo-processing";
import {isUuid} from "../../../../lib/panel";
import {photoBucket} from "../../../../lib/intake";
export const dynamic="force-dynamic";
export const runtime="nodejs";
const headers={"Cache-Control":"no-store","X-Content-Type-Options":"nosniff","Content-Security-Policy":"default-src 'none'; sandbox"};
const unavailable=()=>new Response(null,{status:404,headers});
export async function GET(_request:Request,{params}:{params:Promise<{id:string}>}){
 const {id}=await params;
 if(!isUuid(id))return unavailable();
 const url=process.env.NEXT_PUBLIC_SUPABASE_URL,key=process.env.SUPABASE_MEDIA_SERVICE_ROLE_KEY;
 if(!url||!key)return unavailable();
 // Server-only: never expose this client, key, storage URL or original bytes.
 const client=createClient(url,key,{auth:{persistSession:false,autoRefreshToken:false,detectSessionInUrl:false},global:{fetch:(input,init)=>fetch(input,{...init,cache:"no-store"})}});
 try{
  const path=await client.rpc("nucleo_public_photo_path",{p_photo:id});
  if(path.error||typeof path.data!=="string"||!/^[0-9a-f-]{36}\/(0[1-9]|1[0-9]|2[0-5])$/.test(path.data))return unavailable();
  const result=await client.storage.from(photoBucket).download(path.data);
  if(result.error||!result.data||result.data.size>maxProcessedBytes)return unavailable();
  const bytes=await sanitizePhoto(new Uint8Array(await result.data.arrayBuffer()));
  const current=await client.rpc("nucleo_public_photo_path",{p_photo:id});
  if(current.error||current.data!==path.data)return unavailable();
  return new Response(new Uint8Array(bytes),{headers:{...headers,"Content-Type":"image/webp","Content-Disposition":"inline"}});
 }catch{return unavailable();}
}
