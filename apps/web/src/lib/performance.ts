export const goalMetrics={leads:"Leads recebidos",contacts:"Primeiros atendimentos",visits:"Etapa de visita",proposals:"Etapa de proposta",closed:"Negociações fechadas",listings:"Imóveis cadastrados",exclusive:"Cadastros com exclusividade escrita"} as const;
export type GoalMetric=keyof typeof goalMetrics;
export type GoalKind="organization"|"team"|"member";
export type Goals=Partial<Record<GoalMetric,number>>;
export type PerformanceValues=Record<GoalMetric,number>&{overdue:number;cohort_won:number;avg_minutes:number|null;on_time:number};
export type GoalScope={kind:GoalKind;id:string;can_set:boolean;goals:Goals};
export type PerformanceMember={id:string;name:string;role:string;values:PerformanceValues;goals:Goals;can_set:boolean};
export type PerformanceSnapshot={month:string;scope:string;scope_name:string;scopes:{id:string;name:string}[];values:PerformanceValues;goal_scope:GoalScope|null;members:PerformanceMember[]};
export function validMonth(value:unknown):value is string{return typeof value==="string"&&/^(20\d{2}|2100)-(0[1-9]|1[0-2])$/.test(value);}
export function rate(part:number,total:number):number|null{return total>0?Math.round(part/total*1000)/10:null;}
export function goalProgress(actual:number,target:number){return target>0?Math.min(100,Math.max(0,actual/target*100)):0;}
export function minutesLabel(n:number|null){if(n===null)return "—";return n<60?new Intl.NumberFormat("pt-BR",{maximumFractionDigits:1}).format(n)+" min":Math.floor(n/60)+"h "+Math.floor(n%60)+"min";}
