"use server";
import {revalidatePath} from "next/cache";
import {authClient} from "../../../lib/auth/server";
import {isUuid} from "../../../lib/panel";
import {normalizeCsv} from "../../../lib/import-csv";
import {importSizeLimit,quotaValue,validProvider,publicationTierLabels,type ImportDetail} from "../../../lib/integrations";
export type HubFeedback={message:string;success?:boolean;batch?:string};
const val=(f:FormData,k:string)=>String(f.get(k)??"").trim();
async function account(){const c=await authClient();if(!c)return null;const {data:{user},error}=await c.auth.getUser();return error||!user?.email_confirmed_at?null:c;}
function refresh(){revalidatePath("/painel");revalidatePath("/painel/imoveis/[id]","page");}
export async function saveChannel(_:HubFeedback,f:FormData):Promise<HubFeedback>{
 const org=val(f,"org"),provider=val(f,"provider"),standard=quotaValue(val(f,"standard_limit")),highlight=quotaValue(val(f,"highlight_limit")),premium=quotaValue(val(f,"premium_limit"));
 if(!isUuid(org)||!validProvider(provider)||standard===undefined||highlight===undefined||premium===undefined)return {message:"Confira o portal e os limites contratados."};
 const c=await account();if(!c)return {message:"Entre novamente."};
 const r=await c.rpc("nucleo_integration_channel_save",{p_org:org,p_provider:provider,p_standard_label:publicationTierLabels.standard,p_standard_limit:standard,p_highlight_label:publicationTierLabels.highlight,p_highlight_limit:highlight,p_premium_label:publicationTierLabels.premium,p_premium_limit:premium,p_staff:f.get("staff")==="on"});
 if(r.error)return {message:"Não foi possível salvar. Confira as permissões, modalidades e se o limite cobre os imóveis já planejados."};
 refresh();return {success:true,message:"Contrato registrado para planejamento. Nenhum anúncio foi enviado."};
}
export async function setIntegrationAccess(_:HubFeedback,f:FormData):Promise<HubFeedback>{
 const org=val(f,"org"),member=val(f,"member"),enabled=val(f,"enabled");if(!isUuid(org)||!isUuid(member)||!["yes","no"].includes(enabled))return {message:"Permissão inválida."};
 const c=await account();if(!c)return {message:"Entre novamente."};const r=await c.rpc("nucleo_integration_access_set",{p_org:org,p_member:member,p_enabled:enabled==="yes"});
 if(r.error)return {message:"A alteração de acesso não foi autorizada."};refresh();return {success:true,message:"Acesso atualizado."};
}
export async function previewImport(_:HubFeedback,f:FormData):Promise<HubFeedback>{
 const org=val(f,"org"),source=val(f,"source"),file=f.get("file");
 if(!isUuid(org)||!source||source.length>80||!(file instanceof File)||file.size===0||file.size>importSizeLimit||!file.name.toLowerCase().endsWith(".csv"))return {message:"Informe a origem e escolha um CSV de até 5 MB."};
 const c=await account();if(!c)return {message:"Entre novamente."};
 const access=await c.rpc("nucleo_integration_can_manage",{p_org:org});if(access.error||access.data!==true)return {message:"Importação não autorizada."};
 let rows;try{rows=normalizeCsv(new TextDecoder("utf-8",{fatal:true}).decode(await file.arrayBuffer()));}catch(e){return {message:e instanceof Error?e.message:"Arquivo CSV inválido."};}
 const r=await c.rpc("nucleo_integration_import_preview",{p_org:org,p_source:source,p_rows:rows});
 if(r.error||!isUuid(r.data))return {message:"Não foi possível preparar o lote. Confira o formato e divida arquivos grandes."};
 refresh();return {success:true,message:"Prévia criada. Nenhum imóvel foi cadastrado ainda.",batch:r.data};
}
export async function changeImport(_:HubFeedback,f:FormData):Promise<HubFeedback>{
 const org=val(f,"org"),batch=val(f,"batch"),op=val(f,"op");if(!isUuid(org)||!isUuid(batch)||!["commit","cancel"].includes(op))return {message:"Lote inválido."};
 const c=await account();if(!c)return {message:"Entre novamente."};
 const r=await c.rpc(op==="commit"?"nucleo_integration_import_commit":"nucleo_integration_import_cancel",{p_org:org,p_batch:batch});
 if(r.error)return {message:"Não foi possível concluir. Confira as permissões e recarregue o lote antes de tentar novamente."};
 refresh();return {success:true,message:op==="commit"?"Importação concluída. Confira o resultado por imóvel.":"Prévia cancelada.",batch};
}
export async function getImportDetail(org:string,batch:string,page:number):Promise<ImportDetail|null>{
 if(!isUuid(org)||!isUuid(batch)||!Number.isInteger(page)||page<1||page>1000)return null;const c=await account();if(!c)return null;
 const r=await c.rpc("nucleo_integration_import_detail",{p_org:org,p_batch:batch,p_page:page});return r.error?null:r.data as ImportDetail;
}
export async function saveListingChannels(_:HubFeedback,f:FormData):Promise<HubFeedback>{
 const id=val(f,"listing");if(!isUuid(id))return {message:"Imóvel inválido."};
 const choices:Array<{channel_id:string;kind:string}>=[];
 for(const [name,value] of f.entries()){if(!name.startsWith("channel:")||value==="")continue;const channel=name.slice(8);if(!isUuid(channel)||typeof value!=="string"||!["standard","highlight","premium"].includes(value))return {message:"Canal inválido."};choices.push({channel_id:channel,kind:value});}
 const c=await account();if(!c)return {message:"Entre novamente."};
 const publish=val(f,"op")==="publish";
 const r=await c.rpc(publish?"nucleo_integration_publish":"nucleo_integration_listing_save",{p_listing:id,p_selections:choices});
 if(r.error)return {message:"Não foi possível salvar os canais. Confira a autorização e as vagas planejadas disponíveis."};
 refresh();return {success:true,message:publish?(r.data==="pending_internal"?"Solicitação de publicação enviada e canais planejados salvos.":"Publicado no Núcleo; os canais externos continuam em planejamento."):"Canais planejados salvos. Nenhum anúncio foi enviado a portais externos."};
}
