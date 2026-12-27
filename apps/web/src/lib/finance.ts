export const financeRoles=["owner","administrator","manager","agent"];
export const participantRoles={seller:"Vendedor",captor:"Angariador",referrer:"Indicador",manager:"Gerente",director:"Diretor"} as const;
export type Participant=keyof typeof participantRoles;
export const participants=Object.keys(participantRoles) as Participant[];
export type FinanceView="organization"|"team"|"mine";
export type FinanceFilter="all"|"pending"|"receipts"|"payments"|"settings";
export const financeFilters={all:"Visão financeira",pending:"Aprovações",receipts:"Recebimentos",payments:"Comissões",settings:"Configurações"} as const;
export type FinanceRule={id:string;name:string;purpose:"sale"|"rent";property_origin:"internal"|"external";gross_rate_bps:number|null;tax_bps:number;expense_bps:number;seller_bps:number;captor_bps:number;referrer_bps:number;manager_bps:number;director_bps:number;active:boolean;created_at:string};
export type FinanceMember={id:string;name:string;role_key:string;access_level?:"none"|"view"|"manage"};
export type FinanceRow={id:string;listing_title:string;reference_code:string|null;purpose:"sale"|"rent";property_origin:"internal"|"external";final_cents:number;closed_on:string;revision:number;entry_id:string|null;gross_cents:number|null;tax_cents:number|null;expense_cents:number|null;company_cents:number|null;allocated_cents:number|null;received:number;paid:number};
export type FinanceAllocation={id:string;participant_role:Participant;amount_cents:number;member_name:string;paid:number};
export type FinanceMovement={id:string;kind:"receipt"|"payment";amount_cents:number;occurred_on:string;note:string;reversed_at:string|null;reversal_reason:string|null;allocation_id:string|null};
export type FinanceDetail=Pick<FinanceRow,"id"|"listing_title"|"reference_code"|"purpose"|"property_origin"|"final_cents"|"closed_on"|"revision">&{entry:{id:string;rule_name:string;gross:number;tax:number;expense:number;company:number;allocated:number;received:number;allocations:FinanceAllocation[];movements:FinanceMovement[]}|null;rules?:FinanceRule[];members?:FinanceMember[];voided:{id:string;gross_cents:number;void_reason:string;voided_at:string}[]};
export type FinancePayout={id:string;participant_role:Participant;amount_cents:number;closed_on:string;purpose:string;property_origin:string;property_title:string;member_name:string|null;paid:number};
export type FinanceSnapshot={access:"manage"|"view"|"team"|"mine";view:FinanceView;is_owner:boolean;can_manage:boolean;total:number;counts:Partial<Record<FinanceFilter,number>>;metrics:Record<string,number>;items?:FinanceRow[];payouts?:FinancePayout[];rules?:FinanceRule[];access_members?:FinanceMember[]};
export type FinanceQuery={view:FinanceView|"";filter:FinanceFilter;page:number;deal:string|null;month:string;q:string};
export function financeView(x:unknown):FinanceView|""{return x==="organization"||x==="team"||x==="mine"?x:"";}
export function financeFilter(x:unknown):FinanceFilter{return typeof x==="string"&&Object.hasOwn(financeFilters,x)?x as FinanceFilter:"all";}
export function percentageBps(s:string):number|null{
 const v=s.trim();if(!/^\d{1,3}(?:[,.]\d{1,2})?$/.test(v))return null;
 const [a,b=""]=v.replace(",",".").split(".");const n=Number(a)*100+Number(b.padEnd(2,"0"));return n<=10000?n:null;
}
export function bpsText(n:number){return (n/100).toLocaleString("pt-BR",{maximumFractionDigits:2})+"%";}
export function commissionEstimate(amount:number,bps:number){return Number((BigInt(amount)*BigInt(bps)+BigInt(5000))/BigInt(10000));}
export function commissionPreview(gross:number,r:FinanceRule){
 if(!Number.isSafeInteger(gross)||gross<1||gross>999999999999)return null;
 const tax=commissionEstimate(gross,r.tax_bps),expense=Math.min(gross-tax,commissionEstimate(gross,r.expense_bps)),net=gross-tax-expense;
 const shares=Object.fromEntries(participants.map(k=>[k,Number(BigInt(net)*BigInt(r[`${k}_bps`])/BigInt(10000))])) as Record<Participant,number>;
 const allocated=Object.values(shares).reduce((a,b)=>a+b,0);
 return {gross,tax,expense,net,shares,allocated,company:net-allocated};
}

export function financeMonth(x:unknown){return typeof x==="string"&&/^20\d{2}-(0[1-9]|1[0-2])$/.test(x)?x:"";}
