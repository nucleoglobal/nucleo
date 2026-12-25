export type CredentialState="none"|"pending"|"verified"|"rejected"|"revoked";
export type Verification={kind:"company"|"independent";can_submit:boolean;state:CredentialState;creci:string|null;uf:string|null;cnpj:string|null};
export type Release={verified:boolean;complete:boolean;allowed:boolean;mode:"direct"|"required"|"denied";state:"none"|"pending_internal"|"ready"|"rejected"|"stale"|"moderated"|"inactive";request_id:string|null;can_decide:boolean};
export type ReviewCredential={id:string;organization:string;creci_number:string;uf:string;registration_kind:string;cnpj:string|null;state:CredentialState;can_review:boolean};
export type DuplicateFlag={id:string;title:string;organization:string;candidate_title:string;candidate_organization:string;created_at:string};
export const credentialLabels:Record<CredentialState,string>={none:"Não enviada",pending:"Aguardando verificação",verified:"Verificada",rejected:"Não aprovada",revoked:"Revogada"};
export function normalizeCnpj(value:string){const normalized=value.replace(/[.\/-]/g,"").trim().toUpperCase();return /^[A-Z0-9]{12}[0-9]{2}$/.test(normalized)?normalized:null;}
export function validCreci(value:string){return /^[0-9A-Za-z ./-]{1,30}$/.test(value)&&/[0-9]/.test(value);}

export type ProfessionalStatus={title:string;description:string;tone:"success"|"warning"|"danger"|"neutral";link:string};
export function professionalStatus(state:CredentialState|null,org:{kind:string;state:string}):ProfessionalStatus{
 if(state===null)return {title:"Status da verificação indisponível",description:"Não foi possível consultar a credencial agora. Tente novamente.",tone:"neutral",link:"Consultar status"};
 if(state==="verified"&&org.state==="active")return {
  title:org.kind==="company"?"Imobiliária verificada":"Credencial profissional verificada",
  description:"A credencial profissional está validada. A publicação segue as permissões da organização.",
  tone:"success",link:"Ver credencial"
 };
 if(state==="verified")return {title:"Credencial verificada · organização não ativa",description:"A credencial foi validada, mas a organização ainda não está habilitada para publicar.",tone:"warning",link:"Consultar status"};
 if(state==="pending")return {title:"Verificação profissional em análise",description:"A solicitação foi enviada e aguarda conferência. Você pode continuar cadastrando rascunhos.",tone:"warning",link:"Acompanhar verificação"};
 if(state==="rejected")return {title:"Verificação profissional não aprovada",description:"Consulte a situação da credencial antes de solicitar nova verificação.",tone:"danger",link:"Consultar verificação"};
 if(state==="revoked")return {title:"Credencial profissional revogada",description:"A publicação está indisponível enquanto a credencial não for regularizada.",tone:"danger",link:"Consultar verificação"};
 return {title:"Verificação profissional não solicitada",description:"Informe a credencial profissional para habilitar a publicação no portal.",tone:"warning",link:"Solicitar verificação"};
}
export function isCredentialState(value:unknown):value is CredentialState{
 return typeof value==="string"&&Object.hasOwn(credentialLabels,value);
}
