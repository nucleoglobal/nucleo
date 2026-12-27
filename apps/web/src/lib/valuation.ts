import {parseBrazilianDecimal} from "./number-format.ts";
import {categoryLabels} from "./panel.ts";
export const valuationDetailLabels={postal_code:"CEP",street:"Rua",street_number:"Número",complement:"Complemento",building_name:"Empreendimento / condomínio",total_area:"Área total (m²)",bathrooms:"Banheiros",floor:"Andar",year:"Ano de construção",condition:"Estado de conservação",furnishing:"Mobília",condo:"Possui condomínio",condo_fee:"Valor do condomínio (R$)",iptu:"IPTU anual (R$)",features:"Diferenciais do imóvel",condo_features:"Estrutura do condomínio",notes:"Informações adicionais",expected_price:"Pretensão de valor (R$)"} as const;
export type ValuationDetails=Partial<Record<keyof typeof valuationDetailLabels,string>>;
export const valuationPhotoSlots=Array.from({length:25},(_,i)=>String(i+1).padStart(2,"0"));
export const valuationPhotoBucket="nucleo-valuation-photos";
export const valuationPhoneValid=(phone:string)=>/^[0-9+ ()-]{8,24}$/.test(phone)&&phone.replace(/\D/g,"").length>=10&&phone.replace(/\D/g,"").length<=15;
export function readValuationDetails(form:FormData):ValuationDetails|null{const details:ValuationDetails={};for(const key of Object.keys(valuationDetailLabels) as (keyof ValuationDetails)[]){const raw=form.get(key);if(raw===null||raw==="")continue;if(typeof raw!=="string")return null;const value=raw.trim();if(value.length>(["features","condo_features","notes"].includes(key)?1500:160))return null;if(value)details[key]=value;}return details;}
export type ValuationCriteria={details?:ValuationDetails;category:keyof typeof categoryLabels;purpose:"sale"|"rent";city:string;uf:string;neighborhood:string;area:number;bedrooms:number|null;parking:number|null;suites:number|null};
export type Valuation={photos?:string[];id:string;criteria:ValuationCriteria;created_at:string;delivered_at?:string|null;report:{method:string;review_note?:string;sample_count:number;status:"estimated"|"insufficient";low_cents:number|null;mid_cents:number|null;high_cents:number|null;sqm_cents:number|null;comparables:{id:string;area:number;price_cents:number;bedrooms:number|null;parking:number|null;suites:number|null}[]}|null;consent:{recipient:string;granted_at:string;revoked_at:string|null}|null};
export const valuationRoles=["owner","administrator","manager","agent"];
export const contactTerms="Solicito a avaliação gratuita com atendimento e autorizo o Núcleo a entrar em contato comigo sobre o imóvel, a estimativa e eventual interesse em venda ou locação. O atendimento poderá incluir indicação de um profissional parceiro; meus dados não serão enviados a terceiros sem autorização específica. As informações e fotos fornecidas ficarão restritas ao atendimento e à análise do Núcleo. Posso cancelar o contato a qualquer momento.";
export function readValuation(form:FormData){
 const get=(k:string)=>String(form.get(k)??"").trim();
 const category=get("category"),purpose=get("purpose"),city=get("city"),uf=get("uf"),neighborhood=get("neighborhood"),rawArea=get("area");
 const area=parseBrazilianDecimal(rawArea);
 const count=(k:string)=>{const v=get(k);return v===""?null:/^\d{1,3}$/.test(v)&&Number(v)<=100?Number(v):NaN;};
 const bedrooms=count("bedrooms"),parking=count("parking"),suites=count("suites");
 if(!Object.hasOwn(categoryLabels,category)||!["sale","rent"].includes(purpose)||city.length<2||city.length>100||neighborhood.length<2||neighborhood.length>100||!(/^[A-Z]{2}$/.test(uf))||area===null||area<5||area>1000000||[bedrooms,parking,suites].some(Number.isNaN)||(bedrooms!==null&&suites!==null&&suites>bedrooms))return null;
 return {category,purpose,city,uf,neighborhood,area,bedrooms,parking,suites} as ValuationCriteria;
}
