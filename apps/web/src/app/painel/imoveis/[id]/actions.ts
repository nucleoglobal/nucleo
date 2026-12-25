"use server";
import {redirect} from "next/navigation";
import {revalidatePath} from "next/cache";
import {authClient} from "../../../../lib/auth/server";
import {isUuid} from "../../../../lib/panel";
import {sanitizePhoto} from "../../../../lib/photo-processing";
import {parseIntake,photoBucket,photoSlots,photoSignature} from "../../../../lib/intake";
type State={message:string;success?:boolean};
export async function intakeAction(_state:State,form:FormData):Promise<State>{
 const client=await authClient();if(!client)redirect("/entrar");
 const {data:{user},error}=await client.auth.getUser();if(error||!user?.email_confirmed_at)redirect("/entrar");
 const id=String(form.get("id")??""),op=String(form.get("op")??"");
 if(!isUuid(id))return {message:"Imóvel inválido."};
 const intake=await client.rpc("nucleo_listing_intake",{p_listing:id});
 if(intake.error||!intake.data?.can_edit)return {message:"Sem autorização para editar o imóvel."};
 if(op==="save"){
  const details=parseIntake(form),revision=Number(form.get("revision"));
  if(!details||!Number.isSafeInteger(revision)||revision<0)return {message:"Confira os dados do imóvel."};
  const result=await client.rpc("nucleo_save_listing_intake",{p_listing:id,p_revision:revision,p_details:details});
  if(result.error)return {message:"Não foi possível salvar. Confira a permissão, os valores e se a versão ainda está atualizada."};
 }else if(op==="order"){
  const expected=String(form.get("expected")??"").split(",").filter(Boolean),slots=String(form.get("slots")??"").split(",").filter(Boolean);
  if(slots.length>25||expected.length>25||slots.some(s=>!photoSlots.includes(s))||expected.some(s=>!photoSlots.includes(s)))return {message:"Ordem inválida."};
  const result=await client.rpc("nucleo_set_photo_order",{p_listing:id,p_expected:expected,p_slots:slots});
  if(result.error)return {message:"As fotos mudaram. Atualize a ficha e tente novamente."};
 }else if(op==="upload"||op==="delete"){
  const slot=String(form.get("slot")??"");if(!photoSlots.includes(slot))return {message:"Posição inválida."};
  const path=id.toLowerCase()+"/"+slot;
  if(op==="upload"){
   const file=form.get("photo");
   if(!(file instanceof File)||file.size===0||file.size>5242880||!photoSignature(new Uint8Array(await file.slice(0,16).arrayBuffer()),file.type))return {message:"Envie uma imagem JPG, PNG ou WebP de até 5 MB."};
   let safe:Buffer;
   try{safe=await sanitizePhoto(new Uint8Array(await file.arrayBuffer()));}catch{return {message:"Não foi possível processar esta fotografia. Tente outra imagem."};}
   const result=await client.storage.from(photoBucket).upload(path,safe,{contentType:"image/webp",upsert:false,cacheControl:"0"});
   if(result.error)return {message:"Não foi possível enviar. Verifique se a posição está livre e se possui permissão."};
  }else{
   const result=await client.storage.from(photoBucket).remove([path]);
   if(result.error||!result.data?.length)return {message:"Não foi possível remover a fotografia."};
  }
 }else return {message:"Operação indisponível."};
 revalidatePath("/painel/imoveis/"+id);
 return {success:true,message:op==="save"?"Dados do imóvel salvos.":op==="upload"?"Fotografia adicionada.":op==="order"?"Ordem e capa atualizadas.":"Fotografia removida."};
}
