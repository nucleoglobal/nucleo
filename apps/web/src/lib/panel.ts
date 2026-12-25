export const categoryLabels={apartment:"Apartamento",house:"Casa",townhouse:"Sobrado",land:"Terreno",commercial:"Comercial",rural:"Rural",other:"Outro"} as const;
export const roleLabels:Record<string,string>={owner:"Proprietário",administrator:"Administrador",manager:"Gerente",agent:"Corretor",assistant:"Assistente",finance:"Financeiro"};
export const actions={"listing.create":"Cadastrar imóvel","listing.edit_content":"Editar conteúdo","listing.edit_price":"Alterar valor","listing.edit_terms":"Alterar condições","listing.publish":"Publicar anúncio","listing.pause":"Despublicar","listing.mark_sold_rented":"Marcar vendido/alugado","listing.archive":"Arquivar","listing.transfer_assignment":"Alterar responsável"} as const;
export const scopes={none:"Bloqueado",own:"Apenas próprios",assigned:"Atribuídos",team:"Equipe (modelo futuro)",organization:"Toda a imobiliária"} as const;
export const modes={direct:"Direto",required:"Exige aprovação",denied:"Bloqueado"} as const;
export type Org={id:string;name:string;kind:string;state:string;role:string};
export type Listing={id:string;title:string;category:keyof typeof categoryLabels;purpose:"sale"|"rent";price_cents:number;version:number;updated_at:string;can_edit:boolean;edit_mode:string;pending:boolean;publication_state?:"published"|"moderated"|"pending_internal"|"draft"};
export type Member={id:string;name:string;role:string;state:string;self:boolean};
export type PriceRequest={id:string;title:string;old_price_cents:number;proposed_price_cents:number;reason:string;can_approve:boolean;can_reject:boolean};
export type Policy={action:keyof typeof actions;role:string|null;mode:keyof typeof modes};
export type Snapshot={org:Org;canCreate:boolean;canManage:boolean;canReadTeam:boolean;draftCount:number;pendingCount:number;teamCount:number|null;listings:Listing[];requests:PriceRequest[];team:Member[];policies:Policy[]};
export function parseBRL(input:string):number|null {
  const s=input.trim();
  if(!/^(?:\d+|\d{1,3}(?:\.\d{3})+)(?:,\d{1,2})?$/.test(s)) return null;
  const [whole,decimal=""]=s.replaceAll(".","").split(",");
  const cents=Number(whole)*100+Number(decimal.padEnd(2,"0"));
  return Number.isSafeInteger(cents)&&cents>0?cents:null;
}
export function money(cents:number){return new Intl.NumberFormat("pt-BR",{style:"currency",currency:"BRL"}).format(cents/100);}
export function isUuid(value:unknown):value is string{return typeof value==="string"&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(value);}
