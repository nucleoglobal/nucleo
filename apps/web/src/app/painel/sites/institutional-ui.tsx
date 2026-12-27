"use client";
import {emptyInstitutional,formatInstitutionalPhone,formatInstitutionalCep,formatInstitutionalCnpj,institutionalLimits,institutionalIssues,siteStates,type SiteInstitutional} from "../../../lib/site-institutional";
type FieldKey=keyof SiteInstitutional;
export function InstitutionalUI({value,brand,onChange}:{value?:SiteInstitutional;brand:string;onChange:(v:SiteInstitutional)=>void}){
 const v=value??emptyInstitutional(),issues=institutionalIssues(v);
 const change=(key:FieldKey,text:string)=>onChange({...v,[key]:text});
 const field=(key:FieldKey,label:string,placeholder="",options:{wide?:boolean;mode?:"tel"|"email"|"numeric";format?:(s:string)=>string}={})=><label className={"panel-field"+(options.wide?" wide":"")}><span>{label}</span><input value={v[key]} placeholder={placeholder} maxLength={options.format?undefined:institutionalLimits[key]} inputMode={options.mode} onChange={e=>change(key,(options.format?options.format(e.target.value):e.target.value).slice(0,institutionalLimits[key]))}/></label>;
 return <section className="panel-section site-editor institutional-editor"><div className="panel-section-heading"><div><h2>Institucional</h2><p className="panel-help">Estas informações serão exibidas no seu site após a publicação.</p></div></div>
 <div className="site-edit-fields">
 <h3 className="wide institutional-heading">Informações da imobiliária</h3>
 {field("name","Nome da imobiliária",brand,{wide:true})}
 {field("creci","CRECI","Ex.: 12345-J / PR")}
 {field("cnpj","CNPJ","00.000.000/0000-00",{format:formatInstitutionalCnpj})}
 <h3 className="wide institutional-heading">Contato</h3>
 {field("phone","Telefone","(41) 3333-3333",{mode:"tel",format:formatInstitutionalPhone})}
 {field("whatsapp","WhatsApp","(41) 99999-9999",{mode:"tel",format:formatInstitutionalPhone})}
 {field("email","E-mail","contato@imobiliaria.com.br",{mode:"email"})}
 {field("hours","Horário de atendimento","Seg. a sex., 9h às 18h")}
 <h3 className="wide institutional-heading">Endereço</h3>
 {field("cep","CEP","00000-000",{mode:"numeric",format:formatInstitutionalCep})}
 {field("street","Rua / Avenida","")}
 {field("number","Número","")}
 {field("complement","Complemento","")}
 {field("neighborhood","Bairro","")}
 {field("city","Cidade","")}
 <label className="panel-field"><span>Estado</span><select value={v.uf} onChange={e=>change("uf",e.target.value)}><option value="">Selecione</option>{siteStates.map(uf=><option key={uf}>{uf}</option>)}</select></label>
 <h3 className="wide institutional-heading">Redes sociais</h3>
 {field("instagram","Instagram","Usuário sem @",{format:s=>s.replace(/^@/,"")})}
 {field("facebook","Facebook","Nome de usuário da página")}
 </div>{issues.length>0&&<p role="alert" className="panel-help">Confira: {issues.join(", ")}.</p>}</section>;
}
