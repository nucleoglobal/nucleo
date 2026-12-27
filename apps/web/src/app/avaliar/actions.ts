"use server";
import {authClient} from "../../lib/auth/server";
import {readValuation,readValuationDetails,valuationPhoneValid,valuationPhotoSlots,valuationPhotoBucket,type Valuation} from "../../lib/valuation";
import {sanitizePhoto} from "../../lib/photo-processing";
import {photoSignature} from "../../lib/intake";
import {isUuid} from "../../lib/panel";
import {revalidatePath} from "next/cache";
export type State={message:string;result?:Valuation};
export async function requestValuation(org:string|null,_state:State,form:FormData):Promise<State>{
 if(org!==null&&!isUuid(org))return {message:"Organização indisponível."};
 const c=readValuation(form),details=readValuationDetails(form);if(!c||!details)return {message:"Confira a localização, metragem e características."};
 const phone=org===null?String(form.get("phone")??"").trim():null;
 const accept=org===null&&form.get("contact")==="yes";
 if(org===null&&!accept)return {message:"Confirme a solicitação de avaliação com atendimento para continuar."};
 if(org===null&&(!phone||!valuationPhoneValid(phone)))return {message:"Informe um telefone válido com DDD."};
 const client=await authClient();if(!client)return {message:"Não foi possível consultar a avaliação."};
 const {data:{user},error}=await client.auth.getUser();if(error||!user?.email_confirmed_at)return {message:"Entre em sua conta para continuar."};
 const r=await client.rpc("nucleo_valuation_create_v2",{p_org:org,p_category:c.category,p_purpose:c.purpose,p_city:c.city,p_uf:c.uf,p_neighborhood:c.neighborhood,p_area:c.area,p_beds:c.bedrooms,p_parking:c.parking,p_suites:c.suites,p_accept_contact:accept,p_phone:phone||null,p_details:details});
 if(r.error||!r.data)return {message:r.error?.code==="54000"?"Aguarde antes de realizar novas avaliações.":"Não foi possível calcular a avaliação. Tente novamente em instantes."};
 revalidatePath(org?"/painel":"/avaliar");return {message:"",result:org===null?{...(r.data as Valuation),report:null}:r.data as Valuation};
}
export async function revokeContact(id:string){
 if(!isUuid(id))return;
 const client=await authClient();if(!client)return;
 await client.rpc("nucleo_valuation_revoke",{p_id:id});revalidatePath("/avaliar");
}

export async function uploadValuationPhoto(id:string,slot:string,form:FormData):Promise<{success:boolean;message:string}>{
 if(!isUuid(id)||!valuationPhotoSlots.includes(slot))return {success:false,message:"Foto inválida."};
 const file=form.get("photo");if(!(file instanceof File)||file.size===0||file.size>5242880||!photoSignature(new Uint8Array(await file.slice(0,16).arrayBuffer()),file.type))return {success:false,message:"Envie JPG, PNG ou WebP de até 5 MB."};
 const client=await authClient();if(!client)return {success:false,message:"Sessão indisponível."};
 const {data:{user},error}=await client.auth.getUser();if(error||!user?.email_confirmed_at)return {success:false,message:"Entre na sua conta."};
 // Check exact ownership before expensive decoding; Storage checks it again at upload.
 const allowed=await client.rpc("nucleo_valuation_photo_can_upload",{p_id:id,p_slot:slot});
 if(allowed.error||allowed.data!==true)return {success:false,message:"Sem autorização para enviar a foto."};
 let safe:Buffer;try{safe=await sanitizePhoto(new Uint8Array(await file.arrayBuffer()));}catch{return {success:false,message:"Não foi possível processar esta foto."};}
 const r=await client.storage.from(valuationPhotoBucket).upload(id.toLowerCase()+"/"+slot,safe,{contentType:"image/webp",upsert:false,cacheControl:"0"});
 if(r.error)return {success:false,message:"Não foi possível enviar a foto."};
 return {success:true,message:"Foto enviada."};
}
