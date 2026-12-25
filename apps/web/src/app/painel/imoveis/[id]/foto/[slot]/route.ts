import {authClient} from "../../../../../../lib/auth/server";
import {isUuid} from "../../../../../../lib/panel";
import {photoSlots,photoBucket} from "../../../../../../lib/intake";
export const dynamic="force-dynamic";
const headers={"Cache-Control":"private, no-store","X-Content-Type-Options":"nosniff"};
export async function GET(_request:Request,{params}:{params:Promise<{id:string;slot:string}>}){
 const {id,slot}=await params;
 if(!isUuid(id)||!photoSlots.includes(slot))return new Response(null,{status:404,headers});
 const client=await authClient();if(!client)return new Response(null,{status:404,headers});
 const {data:{user},error}=await client.auth.getUser();if(error||!user?.email_confirmed_at)return new Response(null,{status:404,headers});
 const result=await client.storage.from(photoBucket).download(id.toLowerCase()+"/"+slot);
 if(result.error||!result.data||!["image/jpeg","image/png","image/webp"].includes(result.data.type))return new Response(null,{status:404,headers});
 return new Response(result.data,{headers:{...headers,"Content-Type":result.data.type,"Content-Disposition":"inline"}});
}
