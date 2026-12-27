import {authClient} from "../../../../../lib/auth/server";
import {isUuid} from "../../../../../lib/panel";
import {valuationPhotoBucket,valuationPhotoSlots} from "../../../../../lib/valuation";
import {sanitizePhoto} from "../../../../../lib/photo-processing";
export const runtime="nodejs";
export const dynamic="force-dynamic";
const headers={"Cache-Control":"private, no-store","X-Content-Type-Options":"nosniff","Referrer-Policy":"no-referrer"};
export async function GET(_request:Request,{params}:{params:Promise<{id:string;slot:string}>}){
 const {id,slot}=await params;if(!isUuid(id)||!valuationPhotoSlots.includes(slot))return new Response(null,{status:404,headers});
 const client=await authClient();if(!client)return new Response(null,{status:404,headers});
 const {data:{user},error}=await client.auth.getUser();if(error||!user?.email_confirmed_at)return new Response(null,{status:404,headers});
 const r=await client.storage.from(valuationPhotoBucket).download(id.toLowerCase()+"/"+slot);
 if(r.error||!r.data||r.data.size>5242880)return new Response(null,{status:404,headers});
 try{const safe=await sanitizePhoto(new Uint8Array(await r.data.arrayBuffer()));return new Response(new Uint8Array(safe),{headers:{...headers,"Content-Type":"image/webp","Content-Disposition":"inline"}});}catch{return new Response(null,{status:404,headers});}
}
