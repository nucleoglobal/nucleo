"use server";
import {revalidatePath} from "next/cache";
import {authClient} from "../../lib/auth/server";
import {isUuid} from "../../lib/panel";
import {maxProfileUpload,profilePhotoBucket,profilePhotoPath,validProfileName} from "../../lib/profile";
import {sanitizeProfilePhoto} from "../../lib/photo-processing";
export type ProfileFeedback={message:string;success?:boolean;state?:string};
async function session(){const client=await authClient();if(!client)return null;const {data:{user},error}=await client.auth.getUser();return error||!user?.email_confirmed_at?null:{client,user};}
function refresh(){revalidatePath("/conta");revalidatePath("/painel");}
export async function changeProfileName(_:ProfileFeedback,form:FormData):Promise<ProfileFeedback>{
 const name=form.get("name");if(!validProfileName(name))return {message:"Informe um nome válido de 2 a 120 caracteres."};
 const s=await session();if(!s)return {message:"Entre novamente na sua conta."};
 const r=await s.client.rpc("nucleo_profile_name_request",{p_name:name.trim()});
 if(r.error)return {message:"Não foi possível alterar o nome. Confira se ele é diferente do nome atual e tente novamente."};
 refresh();return {message:r.data==="pending"?"Solicitação enviada ao gerente. Seu nome atual permanece até a aprovação.":"Nome atualizado.",success:true,state:r.data};
}
export async function cancelProfileName(_:ProfileFeedback,form:FormData):Promise<ProfileFeedback>{
 const id=form.get("id");if(!isUuid(id))return {message:"Solicitação inválida."};
 const s=await session();if(!s)return {message:"Entre novamente na sua conta."};
 const r=await s.client.rpc("nucleo_profile_name_cancel",{p_request:id});
 if(r.error)return {message:"A solicitação não está mais disponível."};
 refresh();return {message:"Solicitação cancelada.",success:true};
}
export async function saveProfilePhoto(_:ProfileFeedback,form:FormData):Promise<ProfileFeedback>{
 const s=await session();if(!s)return {message:"Entre novamente na sua conta."};
 const file=form.get("photo");
 if(!(file instanceof File)||file.size===0||file.size>maxProfileUpload)return {message:"Escolha uma foto de até 5 MB (JPG, PNG ou WebP)."};
 try{
  const bytes=await sanitizeProfilePhoto(new Uint8Array(await file.arrayBuffer()));
  const r=await s.client.storage.from(profilePhotoBucket).upload(profilePhotoPath(s.user.id),bytes,{contentType:"image/webp",upsert:true,cacheControl:"0"});
  if(r.error)return {message:"Não foi possível salvar a foto. Tente novamente."};
  refresh();return {message:"Foto atualizada.",success:true};
 }catch{return {message:"Arquivo de imagem inválido. Escolha JPG, PNG ou WebP."};}
}
export async function removeProfilePhoto(_:ProfileFeedback):Promise<ProfileFeedback>{
 const s=await session();if(!s)return {message:"Entre novamente na sua conta."};
 const r=await s.client.storage.from(profilePhotoBucket).remove([profilePhotoPath(s.user.id)]);
 if(r.error)return {message:"Não foi possível remover a foto."};
 refresh();return {message:"Foto removida.",success:true};
}
export async function decideProfileName(_:ProfileFeedback,form:FormData):Promise<ProfileFeedback>{
 const org=form.get("org"),id=form.get("id"),decision=form.get("decision");
 if(!isUuid(org)||!isUuid(id)||(decision!=="approve"&&decision!=="reject"))return {message:"Decisão inválida."};
 const s=await session();if(!s)return {message:"Entre novamente na sua conta."};
 const r=await s.client.rpc("nucleo_profile_name_decide",{p_org:org,p_request:id,p_approve:decision==="approve"});
 if(r.error)return {message:"A solicitação não está mais disponível para sua decisão.",success:false};
 refresh();revalidatePath("/conta/revisao");return {message:r.data==="rejected"?"Solicitação recusada.":r.data==="pending"?"Sua aprovação foi registrada. Ainda há outro gerente responsável.":"Nome aprovado e atualizado.",success:true,state:r.data};
}
