"use server";
import {authClient} from "../../../lib/auth/server";
import {invokeFlow} from "../../../lib/flow-engine";
import {isUuid} from "../../../lib/panel";
import {descriptionFacts,descriptionSchema,renderDescriptions,descriptionEditorialInstructions,type DescriptionBalance} from "../../../lib/listing-description";
const errorMessage="Não foi possível gerar a descrição agora. Tente novamente em instantes.";
function balance(data:unknown):DescriptionBalance|null{
 if(!data||typeof data!=="object")return null;
 const b=data as DescriptionBalance;
 return Number.isSafeInteger(b.total)&&Number.isSafeInteger(b.remaining)&&b.total>=0&&b.remaining>=0&&b.remaining<=b.total?b:null;
}
export async function getDescriptionBalance(org:string,listing:string|null){
 if(!isUuid(org)||(listing!==null&&!isUuid(listing)))return null;
 const client=await authClient();if(!client)return null;
 const {data:{user},error}=await client.auth.getUser();if(error||!user?.email_confirmed_at)return null;
 const r=await client.rpc("nucleo_description_balance",{p_org:org,p_listing:listing});
 return r.error?null:balance(r.data);
}
export async function generateDescriptions(org:string,listing:string|null,form:FormData):Promise<{suggestions?:string[];balance:DescriptionBalance|null;message?:string}>{
 if(!isUuid(org)||(listing!==null&&!isUuid(listing)))return {balance:null,message:errorMessage};
 const client=await authClient();if(!client)return {balance:null,message:errorMessage};
 const {data:{user},error}=await client.auth.getUser();if(error||!user?.email_confirmed_at)return {balance:null,message:errorMessage};
 const quota=await client.rpc("nucleo_description_balance",{p_org:org,p_listing:listing});
 const before=quota.error?null:balance(quota.data);
 if(!before)return {balance:null,message:errorMessage};
 if(before.remaining===0)return {balance:before,message:"Suas gerações deste mês foram utilizadas."};
 let identity;
 if(listing!==null){
  const r=await client.rpc("nucleo_listing_intake",{p_listing:listing});
  if(r.error||!r.data?.can_edit||r.data.organization_id!==org)return {balance:before,message:errorMessage};
  identity={category:r.data.category,purpose:r.data.purpose,price_cents:r.data.price_cents};
 }
 const facts=descriptionFacts(form,identity);
 if(!facts)return {balance:before,message:"Preencha mais características do imóvel antes de gerar a descrição."};
 const result=await invokeFlow({feature:"description",org,actor:user.id,team:null,listing,
  instructions:descriptionEditorialInstructions,
  input:{category:facts.category,purpose:facts.purpose,facts:facts.facts.map(f=>({key:f.key,label:f.key==="location"?"localização":f.key==="condo_other"?"outras comodidades informadas pelo corretor":f.text}))},schema:descriptionSchema(facts),schemaName:"nucleo_listing_description_editorial",validate:v=>renderDescriptions(facts,v)});
 const after=await client.rpc("nucleo_description_balance",{p_org:org,p_listing:listing});
 const updated=after.error?null:balance(after.data);
 return result.ok?{suggestions:result.value,balance:updated??{total:before.total,remaining:Math.max(0,before.remaining-1)}}:{balance:updated??before,message:errorMessage};
}
