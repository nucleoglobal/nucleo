"use server";
import {redirect} from "next/navigation";
import {revalidatePath} from "next/cache";
import {authClient} from "../../lib/auth/server";
import {actions,categoryLabels,isUuid,parseBRL,roleLabels,scopes,modes} from "../../lib/panel";
type State={message:string;success?:boolean};
const field=(data:FormData,name:string)=>typeof data.get(name)==="string"?String(data.get(name)).trim():"";
const within=(s:string,min:number,max:number)=>s.length>=min&&s.length<=max;
const has=(obj:object,key:string)=>Object.hasOwn(obj,key);
export async function mutatePanel(_previous:State,form:FormData):Promise<State>{
 const client=await authClient();
 if(!client) redirect("/entrar");
 const {data:{user},error}=await client.auth.getUser();
 if(error||!user?.email_confirmed_at) redirect("/entrar");
 const op=field(form,"op"),org=field(form,"org"),id=field(form,"id");
 if(!isUuid(org)) return {message:"Organização inválida."};
 let rpc:string,args:Record<string,unknown>;
 if(op==="create"){
   const category=field(form,"category"),purpose=field(form,"purpose"),title=field(form,"title"),price=parseBRL(field(form,"price"));
   if(!has(categoryLabels,category)||!["sale","rent"].includes(purpose)||!within(title,3,180)||price===null) return {message:"Confira o título, categoria, finalidade e valor (ex.: 450.000,00)."};
   rpc="nucleo_panel_create_draft";args={p_org:org,p_category:category,p_purpose:purpose,p_title:title,p_price_cents:price};
 }else if(op==="price"){
   const price=parseBRL(field(form,"price")),version=Number(field(form,"version")),reason=field(form,"reason");
   if(!isUuid(id)||price===null||!Number.isSafeInteger(version)||version<1||!within(reason,3,500))return {message:"Confira o valor e o motivo da alteração."};
   rpc="nucleo_panel_change_price";args={p_listing:id,p_base_version:version,p_price_cents:price,p_reason:reason};
 }else if(op==="decision"){
   const approval=field(form,"decision"),reason=field(form,"reason");
   if(!isUuid(id)||!["approve","reject"].includes(approval)||!within(reason,3,500))return {message:"Informe a decisão e o motivo."};
   rpc="nucleo_panel_decide_price";args={p_request:id,p_approve:approval==="approve",p_reason:reason};
 }else if(op==="role"){
   const role=field(form,"role");
   if(!isUuid(id)||role==="owner"||!has(roleLabels,role))return {message:"Selecione um cargo válido."};
   rpc="nucleo_panel_set_role";args={p_org:org,p_member:id,p_role:role};
 }else if(op==="permission"){
   const action=field(form,"action"),scope=field(form,"scope");
   if(!isUuid(id)||!has(actions,action)||!has(scopes,scope)||scope==="team")return {message:"Selecione a permissão e seu alcance."};
   rpc="nucleo_panel_set_permission";args={p_org:org,p_member:id,p_action:action,p_scope:scope};
 }else if(op==="policy"){
   const action=field(form,"action"),role=field(form,"role"),mode=field(form,"mode");
   if(!has(actions,action)||["listing.create","listing.edit_content","listing.manage_owner"].includes(action)||!has(roleLabels,role)||role==="owner"||!has(modes,mode))return {message:"Selecione uma regra válida."};
   rpc="nucleo_panel_set_policy";args={p_org:org,p_action:action,p_role:role,p_mode:mode};
 }else return {message:"Operação indisponível."};
 const result=await client.rpc(rpc,args);
 if(result.error)return {message:"Não foi possível concluir. Verifique as permissões, os dados e se a versão ainda está atualizada."};
 revalidatePath("/painel");
 if(op==="price"&&result.data?.[0]?.outcome==="pending")return {success:true,message:"Solicitação registrada. O valor atual não foi alterado."};
 if(op==="decision"&&result.data==="stale")return {message:"Solicitação desatualizada; não houve alteração do valor."};
 return {success:true,message:op==="create"?"Rascunho salvo. Nenhum anúncio foi publicado.":"Alteração registrada com sucesso."};
}
