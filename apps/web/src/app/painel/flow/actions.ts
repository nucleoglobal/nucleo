"use server";
import {authClient} from "../../../lib/auth/server";
import {isUuid} from "../../../lib/panel";
import {validRules,type FlowRule,type FlowSnapshot} from "../../../lib/flow";
import {invokeFlow} from "../../../lib/flow-engine";
import {revalidatePath} from "next/cache";
async function workspace(org:string,team:string|null){
 if(!isUuid(org)||(team!==null&&!isUuid(team)))return null;
 const client=await authClient();if(!client)return null;
 const {data:{user},error}=await client.auth.getUser();if(error||!user?.email_confirmed_at)return null;
 const result=await client.rpc("nucleo_flow_scope_snapshot",{p_org:org,p_team:team});
 return result.error||!result.data?null:{client,actor:user.id,data:result.data as FlowSnapshot};
}
export async function activateFlow(org:string,team:string|null,revision:number,rules:FlowRule[]){
 const w=await workspace(org,team);
 if(!w||!Number.isSafeInteger(revision)||revision<0||!validRules(rules,w.data.members,w.data.teams))return {ok:false,message:"Confira os participantes e as condições das regras."};
 const result=await w.client.rpc("nucleo_flow_scope_activate",{p_org:org,p_team:team,p_expected:revision,p_rules:rules});
 if(result.error)return {ok:false,message:"Não foi possível ativar. Atualize a página e confira as permissões e a versão."};
 revalidatePath("/painel");return {ok:true,message:"Distribuição ativada.",revision:Number(result.data)};
}
export async function registerFlowLead(org:string,team:string|null,id:string,form:FormData){
 const w=await workspace(org,team);if(!w||!isUuid(id))return {ok:false,message:"Acesso indisponível."};
 const get=(k:string)=>String(form.get(k)??"").trim();
 const name=get("name"),contact=get("contact"),purpose=get("purpose"),source=get("source"),region=get("region"),category=get("category");
 if(name.length<2||name.length>180||contact.length>180||source.length>100||region.length>150||!["sale","rent"].includes(purpose)||!["","apartment","house","townhouse","land","commercial","rural","other"].includes(category))return {ok:false,message:"Confira os dados do lead."};
 const r=await w.client.rpc("nucleo_flow_scope_register",{p_org:org,p_team:team,p_id:id,p_name:name,p_contact:contact,p_purpose:purpose,p_source:source,p_region:region,p_category:category});
 if(r.error)return {ok:false,message:"Não foi possível registrar o lead."};
 revalidatePath("/painel");return {ok:true,message:r.data.assigned_member?"Lead registrado e distribuído.":"Lead registrado na fila sem responsável."};
}
// Only generates a PROPOSAL. Never grants AI access to database writes, lead PII or credentials.
export async function proposeFlow(org:string,team:string|null,prompt:string,current:FlowRule[]){
 const w=await workspace(org,team);
 if(!w||typeof prompt!=="string"||prompt.trim().length<3||prompt.length>4000||!Array.isArray(current)||JSON.stringify(current).length>90000)return {ok:false,message:"Confira a solicitação."};
 const string={type:"string"},integer={type:"integer"};
 const rule={type:"object",additionalProperties:false,required:["name","purpose","source","region","category","start","end","mode","targets"],properties:{name:string,purpose:{type:"string",enum:["all","sale","rent"]},source:string,region:string,category:{type:"string",enum:["","apartment","house","townhouse","land","commercial","rural","other"]},start:integer,end:integer,mode:{type:"string",enum:team===null?["round_robin","own","queue","team"]:["round_robin","own","queue"]},targets:{type:"array",items:{type:"object",additionalProperties:false,required:["id","weight"],properties:{id:string,weight:integer}}}}};
 const result=await invokeFlow({feature:"distribution",org,actor:w.actor,team,instructions:"Você é Flow, assistente de regras de distribuição imobiliária. Proponha somente regras no schema. Nunca execute ações. Regras são avaliadas em ordem, primeira correspondente vence; sem correspondência vai para fila. Horário minutos 0-1439, end pode ser 1440, start=end significa dia todo; intervalos atravessam meia-noite. purpose all/sale/rent, source e region vazios significam qualquer, category vazio qualquer. round_robin usa IDs reais dos membros com peso inteiro 1..100, own atribui ao criador, queue sem responsável; own e queue têm targets vazios. No Flow Global, mode team distribui entre IDs de equipes; cada equipe executa suas regras internas. Nunca use mode team em escopo de equipe. Preserve regras existentes salvo alterações pedidas. Não invente membros, dados, capacidades ou critérios. Caso ambiguidades, nomes não encontrados ou requisito não suportado, peça esclarecimento (ready=false e rules=[]). Nunca inclua informações privadas na resposta. Responda em português.",
 input:{members:w.data.members.map(({id,name,role})=>({id,name,role})),teams:w.data.teams.map(({id,name})=>({id,name})),scope:w.data.scope_name,current,request:prompt},
 schemaName:"flow_proposal",schema:{type:"object",additionalProperties:false,required:["ready","message","rules"],properties:{ready:{type:"boolean"},message:string,rules:{type:"array",items:rule}}},
 validate:(value:unknown):{ok:boolean;message:string;rules?:FlowRule[]}|null=>{
  if(!value||typeof value!=="object")return null;
  const v=value as {ready?:unknown;message?:unknown;rules?:unknown};
  if(typeof v.message!=="string"||typeof v.ready!=="boolean")return null;
  if(!v.ready)return {ok:false,message:v.message.slice(0,1200)};
  if(!validRules(v.rules,w.data.members,w.data.teams)||(team!==null&&v.rules.some(r=>r.mode==="team")))return null;
  return {ok:true,message:v.message.slice(0,1200),rules:v.rules};
 }});
 return result.ok?result.value:{ok:false,message:result.message};
}
