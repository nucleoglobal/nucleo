import {NumericInput} from "../../components/numeric-input";
import type {ReactNode} from "react";
import {CondominiumFields} from "./condominium-fields";
import {DescriptionField,type DescriptionConfig} from "./description-field";
import {states,type IntakeDetails} from "../../../lib/intake";
import {categoryLabels} from "../../../lib/panel";

export function Field({label,children,wide=false}:{label:string;children:ReactNode;wide?:boolean}){
 return <label className={"panel-field"+(wide?" property-wide":"")}><span>{label}</span>{children}</label>;
}
export function PropertySection({id,title,description,children}:{id:string;title:string;description?:string;children:ReactNode}){
 return <section id={id} className="property-section"><div className="property-section-header"><h2>{title}</h2>{description&&<p>{description}</p>}</div><div className="property-section-body">{children}</div></section>;
}
const currency=(n:number|null|undefined)=>n==null?"":(n/100).toLocaleString("pt-BR",{minimumFractionDigits:2,maximumFractionDigits:2});
function Select({name,value,options}:{name:string;value?:string|null;options:Record<string,string>}){
 return <select name={name} defaultValue={value??""}><option value="">Não informado</option>{Object.entries(options).map(([k,v])=><option key={k} value={k}>{v}</option>)}</select>;
}
export function BasicFields(){
 return <PropertySection id="identificacao" title="Identificação" description="Dados principais para organizar o imóvel e sua oferta."><div className="property-grid"><Field label="Título do imóvel *" wide><input name="title" required minLength={3} maxLength={180} placeholder="Ex.: Apartamento com 2 quartos no Água Verde"/></Field><Field label="Tipo do imóvel *"><select name="category">{Object.entries(categoryLabels).map(([k,v])=><option key={k} value={k}>{v}</option>)}</select></Field><Field label="Finalidade *"><select name="purpose"><option value="sale">Venda</option><option value="rent">Locação</option></select></Field><Field label="Valor (R$) *"><NumericInput money name="price" placeholder="450.000,00" required/></Field></div></PropertySection>;
}
export function PropertyFields({details:d,descriptionConfig}:{details?:IntakeDetails|null;descriptionConfig?:DescriptionConfig}){
 return <>
 <PropertySection id="localizacao" title="Localização" description="O endereço (rua e número) será exibido no anúncio e no mapa após a publicação. O complemento permanece restrito."><div className="property-grid">
 <Field label="CEP"><input name="postal_code" inputMode="numeric" maxLength={9} placeholder="00000-000" defaultValue={d?.postal_code??""}/></Field>
 <Field label="Cidade *"><input name="city" required minLength={2} maxLength={120} defaultValue={d?.city??""} placeholder="Curitiba"/></Field>
 <Field label="Estado *"><select name="uf" required defaultValue={d?.uf??""}><option value="">Selecione</option>{states.map(v=><option key={v}>{v}</option>)}</select></Field>
 <Field label="Rua / Avenida *"><input name="street" required minLength={2} maxLength={200} defaultValue={d?.street} placeholder="Logradouro"/></Field>
 <Field label="Número *"><input name="street_number" required maxLength={30} defaultValue={d?.street_number}/></Field>
 <Field label="Bairro *"><input name="neighborhood" required minLength={2} maxLength={120} defaultValue={d?.neighborhood}/></Field>
 <Field label="Complemento / unidade"><input name="complement" maxLength={100} defaultValue={d?.complement} placeholder="Apto, bloco, unidade"/></Field>
 <Field label="Andar"><input name="floor" type="number" min={-20} max={300} defaultValue={d?.floor??""}/></Field>
 </div></PropertySection>
 <PropertySection id="caracteristicas" title="Características"><div className="property-grid">
 <Field label="Área privativa (m²)"><input name="area_m2" inputMode="decimal" defaultValue={d?.area_m2??""}/></Field>
 <Field label="Área total (m²)"><input name="total_area_m2" inputMode="decimal" defaultValue={d?.total_area_m2??""}/></Field>
 {([["bedrooms","Quartos"],["suites","Suítes"],["bathrooms","Banheiros"],["parking","Vagas"]] as const).map(([key,label])=><Field label={label} key={key}><input name={key} type="number" min={0} max={100} defaultValue={d?.[key]??""}/></Field>)}
 <Field label="Mobília"><Select name="furnishing" value={d?.furnishing} options={{none:"Sem mobília",partial:"Semimobiliado",full:"Mobiliado"}}/></Field>
 <Field label="Condição"><Select name="condition" value={d?.condition} options={{new:"Novo",good:"Em bom estado",renovation:"Precisa de reforma",under_construction:"Em construção"}}/></Field>
 <Field label="Ocupação"><Select name="occupancy" value={d?.occupancy} options={{vacant:"Desocupado",occupied:"Ocupado",rented:"Locado"}}/></Field>
 <Field label="Diferenciais do imóvel" wide><textarea name="features" maxLength={2000} rows={3} defaultValue={d?.features} placeholder="Sacada, face norte, churrasqueira privativa, móveis planejados..."/></Field>
 </div></PropertySection>
 <PropertySection id="condominio" title="Condomínio e empreendimento" description="Selecione apenas as comodidades disponíveis nas áreas comuns."><CondominiumFields details={d}/></PropertySection>
 <PropertySection id="valores" title="Valores e condições"><div className="property-grid">
 <Field label="Condomínio mensal (R$)"><NumericInput money name="condo_cents" defaultValue={currency(d?.condo_cents)} placeholder="0,00"/></Field>
 <Field label="IPTU anual (R$)"><NumericInput money name="iptu_annual_cents" defaultValue={currency(d?.iptu_annual_cents)} placeholder="0,00"/></Field>
 </div></PropertySection>
 <PropertySection id="descricao" title="Descrição do anúncio" description="Este texto ficará público ao publicar. Não inclua dados pessoais ou informações privadas do proprietário."><DescriptionField initial={d?.description} config={descriptionConfig}/></PropertySection>
 </>;
}
export function PropertyNav({create=false,photos=true,release=false,management=false,owner=false,terms=false}:{create?:boolean;photos?:boolean;release?:boolean;management?:boolean;owner?:boolean;terms?:boolean}){
 const items=[...(management?[["gestao","Gestão do imóvel"]]:[]),...(owner?[["proprietario","Proprietário"]]:[]),...(terms?[["angariacao","Angariação"]]:[]),...(management?[["historico","Histórico"]]:[]),...(create?[["identificacao","Identificação"]]:[]),["localizacao","Localização"],["caracteristicas","Características"],["condominio","Condomínio"],["valores","Valores e condições"],["descricao","Descrição"],...(photos?[["fotos","Fotografias"]]:[]),...(release?[["publicacao","Publicação"]]:[])];
 return <nav className="property-navigation" aria-label="Seções da ficha">{items.map(([id,label])=><a key={id} href={"#"+id}>{label}<span aria-hidden="true">›</span></a>)}</nav>;
}
