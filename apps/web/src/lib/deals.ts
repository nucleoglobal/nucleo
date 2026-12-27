import {crmViewFor,type CrmView} from "./crm.ts";
export const dealStates={all:"Todos",open:"Em andamento",closed:"Concluídos",cancelled:"Cancelados",agenda:"Agenda"} as const;
export type DealFilter=keyof typeof dealStates;
export const itemStates={scheduled:"Agendada",completed:"Realizada",cancelled:"Cancelada",sent:"Enviada",accepted:"Aceita",rejected:"Recusada",withdrawn:"Retirada"} as const;
export type DealItem={id:string;kind:"visit"|"proposal";state:keyof typeof itemStates;scheduled_at:string|null;amount_cents:number|null;note:string;created_at:string};
export type Deal={id:string;lead_id:string;listing_id:string|null;listing_title:string;reference_code:string|null;property_origin:"internal"|"external";external_partner:string|null;purpose:"sale"|"rent";state:Exclude<DealFilter,"all"|"agenda">;final_cents:number|null;closed_on:string|null;revision:number;customer:string;responsible:string;team_name:string|null;updated_at:string;next_visit:string|null;latest_proposal:number|null};
export type DealEvent={id:string;event:string;actor:string;occurred_at:string;note:string};
export type DealDetail=Pick<Deal,"id"|"lead_id"|"listing_title"|"reference_code"|"property_origin"|"external_partner"|"purpose"|"state"|"revision"|"customer"|"final_cents"|"closed_on">&{can_reopen:boolean;total:number;items:DealItem[];events:DealEvent[]};
export type DealResult={total:number;counts:Record<DealFilter,number>;items:Deal[]};
export type DealCandidate={id:string;name:string;purpose:"sale"|"rent";reference:string|null};
export type DealPicker={total:number;items:{id:string;name:string;listing_title:string|null;reference_code:string|null;responsible_name:string;purpose:string}[]};
export type DealQuery={pick:boolean;leadQ:string;leadPage:number;view:CrmView;filter:DealFilter;q:string;page:number;selected:string|null;lead:string|null;itemPage:number};
export const dealFilterFor=(x:unknown):DealFilter=>typeof x==="string"&&Object.hasOwn(dealStates,x)?x as DealFilter:"all";
export const dealViewFor=crmViewFor;
export function dealPage(x:unknown){return typeof x==="string"&&/^\d{1,6}$/.test(x)?Math.max(1,Number(x)):1;}
export function dealLocalDate(x:string){if(!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$/.test(x))return null;const d=new Date(x+"-03:00");return Number.isFinite(d.getTime())&&new Date(d.getTime()-3*3600000).toISOString().slice(0,16)===x?d.toISOString():null;}
export function dealDate(x:string|null){return x?new Intl.DateTimeFormat("pt-BR",{dateStyle:"short",timeStyle:"short",timeZone:"America/Sao_Paulo"}).format(new Date(x)):"—";}

export function normalizeExternalProperty(title:string,partner:string,reference:string){const t=title.trim(),p=partner.trim(),r=reference.trim();return t.length>=1&&t.length<=180&&p.length<=180&&r.length<=80?{title:t,partner:p||null,reference:r||null}:null;}
