export const categoryLabels={apartment:"Apartamento",house:"Casa",townhouse:"Sobrado",land:"Terreno",commercial:"Comercial",rural:"Rural",other:"Outro"} as const;
export const roleLabels:Record<string,string>={owner:"Proprietário",administrator:"Administrador",manager:"Gerente",agent:"Corretor",assistant:"Assistente",finance:"Financeiro"};
export const actions={"listing.create":"Cadastrar imóvel","listing.edit_content":"Editar conteúdo","listing.edit_price":"Alterar valor","listing.edit_terms":"Alterar condições","listing.publish":"Publicar anúncio","listing.pause":"Despublicar","listing.mark_sold_rented":"Marcar vendido/alugado","listing.archive":"Arquivar","listing.transfer_assignment":"Alterar responsável","listing.manage_owner":"Consultar e editar proprietário"} as const;
export const scopes={none:"Bloqueado",own:"Apenas próprios",assigned:"Atribuídos",team:"Equipe (modelo futuro)",organization:"Toda a imobiliária"} as const;
export const modes={direct:"Direto",required:"Exige aprovação",denied:"Bloqueado"} as const;
export type Org={id:string;name:string;kind:string;state:string;role:string};
export type Listing={id:string;reference_code?:string;cover_slot?:string|null;cover_photo?:string|null;private_access?:boolean;title:string;category:keyof typeof categoryLabels;purpose:"sale"|"rent";price_cents:number;version:number;updated_at:string;can_edit:boolean;edit_mode:string;pending:boolean;availability?:Availability;assigned_id?:string;assigned_name?:string;neighborhood?:string|null;city?:string|null;uf?:string|null;management_pending?:boolean;publication_state?:"published"|"moderated"|"pending_internal"|"draft"};
export type Member={id:string;name:string;role:string;state:string;self:boolean};
export type PriceRequest={id:string;title:string;old_price_cents:number;proposed_price_cents:number;reason:string;can_approve:boolean;can_reject:boolean;state?:"pending"|"approved"|"rejected"|"stale"};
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

export const availabilityLabels={available:"Disponível",reserved:"Reservado",unavailable:"Indisponível",sold:"Vendido",rented:"Alugado",archived:"Arquivado"} as const;
export type Availability=keyof typeof availabilityLabels;
export const portfolioViews={general:"Carteira geral",team:"Minha equipe",mine:"Meus imóveis"} as const;
export type PortfolioView=keyof typeof portfolioViews;
export function normalizePortfolioView(value:unknown):PortfolioView{return typeof value==="string"&&Object.hasOwn(portfolioViews,value)?value as PortfolioView:"general";}
export type PortfolioFilters={view:PortfolioView;q:string;purpose:string;category:string;availability:string;member:string;min:string;max:string;page:number};
export type PortfolioResult={total:number;items:Listing[];members:{id:string;name:string}[];counts:Partial<Record<Availability,number>>};
export type PortfolioDetail={availability:Availability;revision:number;assigned_id:string;assigned_name:string;modes:Record<string,string>;owner:{name:string|null;phone:string|null;email:string|null}|null;terms:{acquisition_date:string|null;exclusive:boolean|null;authorization:string|null;commission_bps:number|null;exclusivity_until:string|null}|null;members:{id:string;name:string}[];pending:{id:string;kind:string;reason:string;payload:Record<string,unknown>;can_decide:boolean}|null;has_pending:boolean;events:{id:string;kind:string;occurred_at:string;reason:string;actor:string;details?:{before?:string;after?:string}}[]};

export type SharedListingDetail={id:string;organization_id:string;reference_code:string;title:string;purpose:"sale"|"rent";category:keyof typeof categoryLabels;price_cents:number;availability:Availability;group_id:string;neighborhood:string|null;city:string|null;uf:string|null;assigned_name:string;description:string|null;features:string|null;condo_amenities?:string[];condo_other?:string;bedrooms:number|null;bathrooms:number|null;suites:number|null;parking:number|null;area_m2:number|null;total_area_m2:number|null;condo_cents:number|null;iptu_annual_cents:number|null;furnishing:string|null;condition:string|null;occupancy:string|null;photos:string[]};
