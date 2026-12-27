export type ReputationSummary={org_id:string;count:number;average:number|null;rank:number|null};
export type PublicReview={id:string;rating:number;comment:string;created_at:string;response:string|null};
export type PublicReputation={org_id:string;name:string;kind:string;member_id:string|null;member_name:string|null;average:number|null;count:number;distribution:Record<string,number>;reviews:PublicReview[];professionals:{id:string;name:string;count:number;average:number}[]};
export type ReviewTarget={lead_id:string;org_id:string;org_name:string;member_id:string|null;member_name:string|null;created_at:string};
export type OwnReview=PublicReview&{org_id:string;org_name:string;member_id:string|null;member_name:string|null;state:string};
export type MyReputation={available_total:number;review_total:number;available:ReviewTarget[];reviews:OwnReview[]};
export type ProfessionalReview=PublicReview&{member_id:string|null;member_name:string|null;response_state:string|null;can_reply:boolean};
export type ProfessionalReputation={total:number;items:ProfessionalReview[]};
export const reputationStates:Record<string,string>={pending:"Em moderação",published:"Publicada",hidden:"Ocultada",withdrawn:"Retirada"};
export const reputationReasons={privacy:"Dados pessoais",abuse:"Ofensa ou linguagem inadequada",fraud:"Suspeita de fraude",irrelevant:"Conteúdo fora do contexto",other:"Outro motivo"} as const;
export const reputationPage=(p:unknown)=>typeof p==="string"&&/^\d{1,5}$/.test(p)?Math.max(1,Number(p)):1;
export const scoreLabel=(value:number|null|undefined)=>value==null?"Sem avaliações":value.toLocaleString("pt-BR",{minimumFractionDigits:1,maximumFractionDigits:1});
export function orderReputation(a:ReputationSummary|undefined,b:ReputationSummary|undefined){
 if(!a?.count&&!b?.count)return 0;
 if(!a?.count)return 1;if(!b?.count)return -1;
 return (b.rank??0)-(a.rank??0)||b.count-a.count;
}
