import {authClient} from "../../../../../../lib/auth/server";
import {isUuid} from "../../../../../../lib/panel";
import {photoSlots,photoBucket} from "../../../../../../lib/intake";
import {inventoryThumbnail} from "../../../../../../lib/photo-processing";
export const runtime="nodejs";
export const dynamic="force-dynamic";
const headers={"Cache-Control":"private, no-store","X-Content-Type-Options":"nosniff"};
export async function GET(request:Request,{params}:{params:Promise<{id:string;slot:string}>}){
 const {id,slot}=await params;
 if(!isUuid(id)||!photoSlots.includes(slot))return new Response(null,{status:404,headers});
 const client=await authClient();if(!client)return new Response(null,{status:404,headers});
 const {data:{user},error}=await client.auth.getUser();if(error||!user?.email_confirmed_at)return new Response(null,{status:404,headers});
 const result=await client.storage.from(photoBucket).download(id.toLowerCase()+"/"+slot);
 if(result.error||!result.data||!["image/jpeg","image/png","image/webp"].includes(result.data.type))return new Response(null,{status:404,headers});
 if(new URL(request.url).searchParams.get("size")==="thumbnail"){
  try{const thumbnail=await inventoryThumbnail(new Uint8Array(await result.data.arrayBuffer()));return new Response(new Uint8Array(thumbnail),{headers:{...headers,"Content-Type":"image/webp","Content-Disposition":"inline"}});}catch{return new Response(null,{status:404,headers});}
 }
 return new Response(result.data,{headers:{...headers,"Content-Type":result.data.type,"Content-Disposition":"inline"}});
}
