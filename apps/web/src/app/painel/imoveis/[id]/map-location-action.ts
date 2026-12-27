"use server";
import {revalidatePath} from "next/cache";
import {authClient} from "../../../../lib/auth/server";
import {isUuid} from "../../../../lib/panel";
import {validPosition,approximatePosition} from "../../../../lib/property-map";
export async function saveMapLocation(_state:{message:string},form:FormData){
 const c=await authClient();if(!c)return {message:"Entre novamente."};
 const {data:{user}}=await c.auth.getUser();if(!user?.email_confirmed_at)return {message:"Entre novamente."};
 const id=String(form.get("id")??""),revision=Number(form.get("revision")),op=form.get("op");
 if(!isUuid(id)||!Number.isSafeInteger(revision)||revision<1||!(op==="save"||op==="remove"))return {message:"Localização inválida."};
 const lat=String(form.get("lat")??""),lng=String(form.get("lng")??"");
 const point={latitude:Number(lat),longitude:Number(lng)};
 if(op==="save"&&(!lat||!lng||!validPosition(point)))return {message:"Selecione uma localização válida no Brasil."};
 const p=op==="save"?approximatePosition(point):null;
 const result=await c.rpc("nucleo_save_listing_map",{p_listing:id,p_revision:revision,p_lat:p?.latitude??null,p_lng:p?.longitude??null});
 if(result.error)return {message:"Não foi possível salvar. Atualize a ficha e verifique suas permissões."};
 revalidatePath("/painel/imoveis/"+id);revalidatePath("/explorar");
 return {message:p?"Localização aproximada salva.":"Localização removida do mapa."};
}
