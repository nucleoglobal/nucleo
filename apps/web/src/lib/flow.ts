import {isUuid,categoryLabels} from "./panel.ts";
export type FlowMember={id:string;name:string;role:string};
export type FlowTeam={id:string;name:string};
export type FlowRule={name:string;purpose:"all"|"sale"|"rent";source:string;region:string;category:string;start:number;end:number;mode:"round_robin"|"own"|"queue"|"team";targets:{id:string;weight:number}[]};
export type FlowSnapshot={scope_name:string;team_id:string|null;teams:FlowTeam[];revision:number;rules:FlowRule[];members:FlowMember[];history:{revision:number;activated_at:string}[];leads:{id:string;name:string;purpose:string;source:string;region:string;assigned_member:string|null;team_id:string|null;team_name:string|null;revision:number;rule_index:number|null;created_at:string}[];total:number;queued:number};
export const newRule=(name="Distribuição geral"):FlowRule=>({name,purpose:"all",source:"",region:"",category:"",start:0,end:1440,mode:"round_robin",targets:[]});
export function validRules(value:unknown,members:FlowMember[],teams:FlowTeam[]=[]):value is FlowRule[]{
 if(!Array.isArray(value)||JSON.stringify(value).length>90000)return false;
 const ids=new Set(members.map(m=>m.id));const teamIds=new Set(teams.map(t=>t.id));
 return value.every(r=>r&&Object.keys(r).sort().join(",")==="category,end,mode,name,purpose,region,source,start,targets"&&typeof r.name==="string"&&r.name.trim().length>0&&r.name.length<=100&&["all","sale","rent"].includes(r.purpose)&&typeof r.source==="string"&&r.source.length<=100&&typeof r.region==="string"&&r.region.length<=150&&(r.category===""||Object.hasOwn(categoryLabels,r.category))&&Number.isInteger(r.start)&&r.start>=0&&r.start<1440&&Number.isInteger(r.end)&&r.end>=0&&r.end<=1440&&["round_robin","own","queue","team"].includes(r.mode)&&Array.isArray(r.targets)&&(["round_robin","team"].includes(r.mode)?r.targets.length>0:r.targets.length===0)&&r.targets.every((t:{id:unknown;weight:unknown})=>t&&Object.keys(t).sort().join(",")==="id,weight"&&isUuid(t.id)&&(r.mode==="team"?teamIds.has(t.id):ids.has(t.id))&&typeof t.weight==="number"&&Number.isInteger(t.weight)&&t.weight>=1&&t.weight<=100)&&new Set(r.targets.map((t:{id:string})=>t.id)).size===r.targets.length);
}
const fold=(s:string)=>s.trim().toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g,"");
export type Scenario={purpose:"sale"|"rent";source:string;region:string;category:string;minute:number;creator:string};
export function matches(r:FlowRule,s:Scenario){
 return (r.purpose==="all"||r.purpose===s.purpose)&&(!r.source||fold(r.source)===fold(s.source))&&(!r.region||fold(r.region)===fold(s.region))&&(!r.category||r.category===s.category)&&(r.start===r.end|| (r.start<r.end?s.minute>=r.start&&s.minute<r.end:s.minute>=r.start||s.minute<r.end));
}
export function simulate(rules:FlowRule[],s:Scenario,members:FlowMember[],n=100){
 const r=rules.find(x=>matches(x,s));const counts:Record<string,number>={};let queue=0;
 const active=new Set(members.map(m=>m.id));const targets=r?.targets.filter(t=>active.has(t.id))??[];
 const total=targets.reduce((sum,t)=>sum+t.weight,0);
 for(let i=0;i<n;i++){let id:string|undefined;if(r?.mode==="own"&&active.has(s.creator))id=s.creator;else if(r?.mode==="round_robin"&&total){let slot=i%total;for(const t of targets){slot-=t.weight;if(slot<0){id=t.id;break;}}}if(id)counts[id]=(counts[id]??0)+1;else queue++;}
 return {rule:r?.name??"Sem regra correspondente",counts,queue};
}
export const flowTime=(n:number)=>String(Math.floor(n/60)).padStart(2,"0")+":"+String(n%60).padStart(2,"0");
export const flowRoles=["owner","administrator","manager"];

export function shadowedRules(rules:FlowRule[]){
 const intervals=(r:FlowRule):[number,number][]=>r.start===r.end?[[0,1440]]:r.start<r.end?[[r.start,r.end]]:[[r.start,1440],[0,r.end]];
 const covers=(a:FlowRule,b:FlowRule)=>(a.purpose==="all"||a.purpose===b.purpose)&&(!a.source||fold(a.source)===fold(b.source))&&(!a.region||fold(a.region)===fold(b.region))&&(!a.category||a.category===b.category)&&intervals(b).every(([start,end])=>intervals(a).some(([x,y])=>x<=start&&y>=end));
 return rules.flatMap((r,i)=>{const earlier=rules.slice(0,i).findIndex(a=>covers(a,r));return earlier>=0?[{rule:i,blockedBy:earlier}]:[];});
}

export type FlowPresetKind="team"|"round"|"shift"|"purpose"|"own"|"source"|"region"|"category"|"queue";
export type FlowPresetSettings={criterion?:string;purpose?:"sale"|"rent";start?:number;end?:number};
export function buildFlowPreset(kind:FlowPresetKind,settings:FlowPresetSettings={},exception=false):FlowRule[]{
 const base=newRule();
 const criterion=(settings.criterion??"").trim();
 switch(kind){
  case "shift":
   if(exception){const start=settings.start??1080,end=settings.end??480;if(!Number.isInteger(start)||!Number.isInteger(end)||start<0||start>1439||end<0||end>1440||start===end||(start===0&&end===1440))return [];return [{...base,name:"Plantão específico",start,end}];}
   return [{...base,name:"Horário comercial",start:480,end:1080},{...base,name:"Plantão noturno",start:1080,end:480}];
  case "purpose":
   return exception?[{...base,name:settings.purpose==="rent"?"Locações":"Vendas",purpose:settings.purpose??"sale"}]:[{...base,name:"Equipe de vendas",purpose:"sale"},{...base,name:"Equipe de locação",purpose:"rent"}];
  case "own":return [{...base,name:"Carteira própria",mode:"own",source:"Cadastro manual"}];
  case "source":return criterion&&criterion.length<=100?[{...base,name:"Por origem",source:criterion}]:[];
  case "region":return criterion&&criterion.length<=150?[{...base,name:"Por região",region:criterion}]:[];
  case "category":return Object.hasOwn(categoryLabels,criterion)?[{...base,name:"Por tipo de imóvel",category:criterion}]:[];
  case "queue":return exception?[]:[{...base,name:"Fila manual",mode:"queue"}];
  case "team":return exception?[]:[{...base,name:"Roleta entre equipes",mode:"team"}];
  case "round":return exception?[]:[{...base,name:"Roleta sequencial"}];
 }
}
export function applyFlowPreset(current:FlowRule[],kind:FlowPresetKind,settings:FlowPresetSettings,mode:"replace"|"exception"){
 const preset=buildFlowPreset(kind,settings,mode==="exception");
 if(!preset.length)return current;
 return mode==="replace"?preset:[...preset,...current];
}
