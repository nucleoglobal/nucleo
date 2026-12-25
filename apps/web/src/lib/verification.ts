export type CredentialState="none"|"pending"|"verified"|"rejected"|"revoked";
export type Verification={kind:"company"|"independent";can_submit:boolean;state:CredentialState;creci:string|null;uf:string|null;cnpj:string|null};
export type Release={verified:boolean;complete:boolean;allowed:boolean;mode:"direct"|"required"|"denied";state:"none"|"pending_internal"|"ready"|"rejected"|"stale"|"moderated"|"inactive";request_id:string|null;can_decide:boolean};
export type ReviewCredential={id:string;organization:string;creci_number:string;uf:string;registration_kind:string;cnpj:string|null;state:CredentialState;can_review:boolean};
export type DuplicateFlag={id:string;title:string;organization:string;candidate_title:string;candidate_organization:string;created_at:string};
export const credentialLabels:Record<CredentialState,string>={none:"Não enviada",pending:"Aguardando verificação",verified:"Verificada",rejected:"Não aprovada",revoked:"Revogada"};
export function normalizeCnpj(value:string){const normalized=value.replace(/[.\/-]/g,"").trim().toUpperCase();return /^[A-Z0-9]{12}[0-9]{2}$/.test(normalized)?normalized:null;}
export function validCreci(value:string){return /^[0-9A-Za-z ./-]{1,30}$/.test(value)&&/[0-9]/.test(value);}
