import {authClient} from "../../../lib/auth/server";
import {maxProfilePhoto,profilePhotoBucket,profilePhotoPath} from "../../../lib/profile";
import {sanitizeProfilePhoto} from "../../../lib/photo-processing";
export const dynamic="force-dynamic";
export const runtime="nodejs";
const headers={"Cache-Control":"private, no-store","X-Content-Type-Options":"nosniff","Content-Security-Policy":"default-src 'none'; sandbox"};
const missing=()=>new Response(null,{status:404,headers});
export async function GET(){
 const client=await authClient();if(!client)return missing();
 const {data:{user},error}=await client.auth.getUser();if(error||!user?.email_confirmed_at)return missing();
 try{
  const result=await client.storage.from(profilePhotoBucket).download(profilePhotoPath(user.id));
  if(result.error||!result.data||result.data.size>maxProfilePhoto)return missing();
  const photo=await sanitizeProfilePhoto(new Uint8Array(await result.data.arrayBuffer()));
  return new Response(new Uint8Array(photo),{headers:{...headers,"Content-Type":"image/webp","Content-Disposition":"inline"}});
 }catch{return missing();}
}
