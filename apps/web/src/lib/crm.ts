export const crmRoles=["owner","administrator","manager","agent"];
export const crmStages={new:"Novo",contacted:"Em atendimento",visit:"Visita",proposal:"Proposta",won:"Fechado",lost:"Encerrado"} as const;
export type CrmStage=keyof typeof crmStages;
export const crmFilters={all:"Todos",overdue:"Sem atendimento",queue:"Sem responsável",direct:"Leads diretos",...crmStages,agenda:"Agenda"} as const;
export type CrmFilter=keyof typeof crmFilters;
export type CrmView="all"|"mine"|"team";
export type CrmLead={id:string;name:string;contact:string;purpose:string;source:string;region:string;created_at:string;stage:CrmStage;first_contact_at:string|null;revision:number;updated_at:string|null;next_action_at:string|null;note:string;responsible_id:string|null;responsible_name:string;team_name:string|null;reference_code:string|null;listing_title:string|null;listing_id:string|null;overdue:boolean;can_edit:boolean;can_claim:boolean;assignable?:{id:string;name:string}[]};
export type CrmResult={observed_at:string;total:number;items:CrmLead[];counts:Record<CrmFilter,number>;members:{id:string;name:string}[]};
export type CrmAlert={overdue:number;oldest:string|null};
export const crmViewFor=(role:string,value:unknown):CrmView=>role==="agent"?"mine":value==="mine"||value==="team"||value==="all"?value:role==="manager"?"mine":"all";
export const crmFilterFor=(value:unknown):CrmFilter=>typeof value==="string"&&Object.hasOwn(crmFilters,value)?value as CrmFilter:"all";
export function elapsedLead(iso:string,now=Date.now()){const minutes=Math.max(0,Math.floor((now-Date.parse(iso))/60000));return minutes<60?minutes+" min":minutes<1440?Math.floor(minutes/60)+" h":Math.floor(minutes/1440)+" d";}
// Manual contact only. Never interpret email addresses, extensions or arbitrary text as a phone.
export function whatsappContact(contact:string):string|null{
 const raw=contact.trim();
 if(!/^[+\d ()-]+$/.test(raw))return null;
 let digits=raw.replace(/\D/g,"");
 if(raw.startsWith("+")){
  if(!/^[1-9]\d{9,14}$/.test(digits))return null;
 }else if(digits.length===10||digits.length===11)digits="55"+digits;
 else if(!/^55\d{10,11}$/.test(digits))return null;
 return "https://wa.me/"+digits;
}
