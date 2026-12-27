"use client";
import {useActionState,useEffect,useState,useTransition} from "react";
import {useRouter} from "next/navigation";
import {providers,publicationTierLabels,publicationTierKinds,type Provider,type Channel,type IntegrationSnapshot,type ImportDetail} from "../../../lib/integrations";
import {csvColumns} from "../../../lib/import-csv";
import {saveChannel,setIntegrationAccess,previewImport,changeImport,getImportDetail,type HubFeedback} from "./actions";
import {ChannelConnection} from "./channel-connection";
import {FlowIcon} from "../flow/flow-ui";
const empty:HubFeedback={message:""};
function Feedback({state}:{state:HubFeedback}){return state.message?<p className={"panel-feedback"+(state.success?" success":"")} role="status">{state.message}</p>:null;}
function ChannelForm({org,provider,existing,close}:{org:string;provider:Provider;existing?:Channel;close:()=>void}){
 const [state,action,pending]=useActionState(saveChannel,empty);
 return <form className="integration-editor" action={action}>
   <input name="org" type="hidden" value={org}/>
   <input name="provider" type="hidden" value={provider}/>
   <div className="panel-section-heading"><h3>{providers[provider]}</h3><button type="button" className="panel-secondary" onClick={close}>Fechar</button></div>
   <p className="panel-help">Informe a quantidade de anúncios contratados em cada modalidade. A conexão externa ainda não está ativa.</p>
   <fieldset disabled={pending}>
     <div className="integration-tier-grid">
       <strong>Modalidade</strong><strong>Vagas contratadas</strong>
       {publicationTierKinds.map(kind=><div key={kind} className="integration-tier-row">
         <label htmlFor={"contract-"+provider+"-"+kind}>{publicationTierLabels[kind]}</label>
         <input id={"contract-"+provider+"-"+kind} name={kind+"_limit"} type="number" min={1} max={2147483647} placeholder={kind==="standard"?"Sem limite informado":"Não contratado"} defaultValue={existing?.tiers.find(t=>t.kind===kind)?.slot_limit??""}/>
       </div>)}
     </div>
     <label className="integration-check"><input type="checkbox" name="staff" defaultChecked={existing?.allow_staff_highlights??false}/>Permitir que profissionais autorizados a publicar selecionem destaques.</label>
     <button className="panel-primary" disabled={pending}>{pending?"Salvando…":"Salvar contrato"}</button>
   </fieldset>
   <Feedback state={state}/>
 </form>;
}
function AccessRow({org,id,name,enabled}:{org:string;id:string;name:string;enabled:boolean}){
 const [state,action,pending]=useActionState(setIntegrationAccess,empty);
 return <div className="integration-access-row"><span>{name}</span><form action={action}><input type="hidden" name="org" value={org}/><input type="hidden" name="member" value={id}/><input type="hidden" name="enabled" value={enabled?"no":"yes"}/><button className="panel-secondary" disabled={pending}>{enabled?"Revogar acesso":"Conceder acesso"}</button></form><Feedback state={state}/></div>;
}
function Importer({org,data}:{org:string;data:IntegrationSnapshot}){
 const [state,action,pending]=useActionState(previewImport,empty),[change,changeAction,changing]=useActionState(changeImport,empty);
 const [id,setId]=useState<string|null>(null),[detail,setDetail]=useState<ImportDetail|null>(null),[page,setPage]=useState(1),[loading,startTransition]=useTransition();const router=useRouter();
 function open(batch:string,p=1){setId(batch);setPage(p);setDetail(null);startTransition(async()=>{const d=await getImportDetail(org,batch,p);setDetail(d);});}
 useEffect(()=>{if(state.success&&state.batch){open(state.batch);router.refresh();}},[state,router]);
 useEffect(()=>{if(change.success&&change.batch){open(change.batch);router.refresh();}},[change,router]);
 const statuses={ready:"Pronto",invalid:"Corrigir",duplicate:"Duplicado",imported:"Importado",failed:"Falhou"};
 return <div className="integration-import"><section className="panel-section"><div className="panel-section-heading"><h2>Importar carteira</h2><a className="panel-secondary" download="nucleo-importacao.csv" href={"data:text/csv;charset=utf-8,"+encodeURIComponent("\uFEFF"+csvColumns.join(";")+"\n")}>Baixar modelo CSV</a></div><form className="integration-upload" action={action}><input type="hidden" name="org" value={org}/><label className="panel-field">Sistema de origem<input name="source" required maxLength={80} placeholder="Ex.: Kenlo"/></label><label className="panel-field">Arquivo CSV<input type="file" name="file" accept=".csv,text/csv" required/></label><button className="panel-primary" disabled={pending}>{pending?"Analisando…":"Analisar arquivo"}</button></form><p className="panel-help">Planilhas Excel podem ser exportadas como CSV UTF-8. Até 1.000 imóveis por lote; nenhuma limitação de carteira. Fotos, dados de proprietário e colunas fora do modelo não são importados nesta etapa. XML e XLSX nativo dependem dos adaptadores dos formatos.</p><Feedback state={state}/></section>
 {id&&<section className="panel-section"><div className="panel-section-heading"><h2>Prévia e resultado</h2><button type="button" className="panel-secondary" onClick={()=>{setId(null);setDetail(null);}}>Fechar</button></div>{loading?<p>Consultando lote…</p>:detail?<><div className="integration-stat-grid">{([["total","Total"],["ready","Prontos"],["invalid","Corrigir"],["duplicate","Duplicados"],["imported","Importados"],["failed","Falhas"]] as const).map(([k,label])=><div key={k}><small>{label}</small><strong>{detail.counts[k]}</strong></div>)}</div><div className="integration-table-wrap"><table className="integration-table"><thead><tr><th>Referência</th><th>Imóvel</th><th>Status</th><th>Resultado</th></tr></thead><tbody>{detail.rows.map(r=><tr key={r.row_number}><td>{r.external_ref||"—"}</td><td>{r.listing_id?<a className="panel-detail-link" href={"/painel/imoveis/"+r.listing_id}>{r.title}</a>:r.title||"—"}</td><td>{statuses[r.state]}</td><td>{r.message||"—"}</td></tr>)}</tbody></table></div>{detail.counts.total>25&&<div className="property-actions"><button className="panel-secondary" disabled={page<=1} onClick={()=>open(id,page-1)}>Anterior</button><span>{page} / {Math.ceil(detail.counts.total/25)}</span><button className="panel-secondary" disabled={page*25>=detail.counts.total} onClick={()=>open(id,page+1)}>Próxima</button></div>}{detail.state==="preview"&&<form className="property-actions" action={changeAction}><input type="hidden" name="org" value={org}/><input type="hidden" name="batch" value={id}/><button name="op" value="commit" className="panel-primary" disabled={changing||!detail.counts.ready}>{changing?"Processando…":"Importar "+detail.counts.ready+" rascunhos"}</button><button name="op" value="cancel" className="panel-secondary" disabled={changing}>Cancelar lote</button></form>}<Feedback state={change}/></>:<p role="alert">Lote indisponível.</p>}</section>}
 <section className="panel-section"><h2>Histórico de lotes</h2>{data.batches.length?<div className="integration-batches">{data.batches.map(b=><button key={b.id} onClick={()=>open(b.id)} className="integration-batch"><div><strong>{b.source}</strong><small>{new Date(b.created_at).toLocaleDateString("pt-BR",{timeZone:"America/Sao_Paulo"})}</small></div><span>{b.imported}/{b.total} importados</span><span>{b.state==="preview"?"Prévia":b.state==="committed"?"Concluído":"Cancelado"}</span><FlowIcon name="arrow" size={16}/></button>)}</div>:<p className="panel-help">Nenhum lote importado.</p>}</section></div>;
}
export function HubUI({org,data}:{org:string;data:IntegrationSnapshot|null}){
 const [tab,setTab]=useState<"channels"|"import"|"access">("channels"),[editing,setEditing]=useState<Provider|null>(null),[connection,setConnection]=useState<Provider|null>(null);
 if(!data)return <section className="panel-section"><p role="alert">Não foi possível consultar as integrações.</p></section>;
 return <div className="integration-hub"><nav className="portfolio-view-tabs" aria-label="Integrações"><button aria-current={tab==="channels"?"page":undefined} onClick={()=>setTab("channels")}>Canais de publicação</button><button aria-current={tab==="import"?"page":undefined} onClick={()=>setTab("import")}>Migração de carteira</button>{data.owner&&<button aria-current={tab==="access"?"page":undefined} onClick={()=>setTab("access")}>Acessos</button>}</nav>{tab==="channels"&&<><div className="integration-provider-grid">{(Object.entries(providers) as [Provider,string][]).map(([id,label])=>{const channel=data.channels.find(c=>c.provider===id);return <article className="integration-provider" key={id}><div className="integration-provider-title"><span className="integration-provider-icon"><FlowIcon name="route" size={21}/></span><div><h3>{label}</h3><small>{channel?"Contrato registrado":"Não configurado"}</small></div></div>{channel&&<div className="integration-tier-summary">{channel.tiers.map(t=><div key={t.kind}><span>{publicationTierLabels[t.kind]}</span><strong>{t.used}{t.slot_limit===null?" planejados":"/"+t.slot_limit}</strong></div>)}</div>}<span className="integration-offline">Conector não homologado</span><div className="integration-card-actions"><button className="panel-secondary" onClick={()=>{setConnection(null);setEditing(id);}}>{channel?"Editar contrato":"Configurar contrato"}</button><button className="panel-secondary" onClick={()=>{setEditing(null);setConnection(id);}} aria-expanded={connection===id}>Integração e links</button></div></article>;})}</div>{connection&&<ChannelConnection key={connection} org={org} provider={connection} close={()=>setConnection(null)}/>}
{editing&&<ChannelForm key={editing} org={org} provider={editing} existing={data.channels.find(c=>c.provider===editing)} close={()=>setEditing(null)}/>}</>}{tab==="import"&&<Importer org={org} data={data}/>}{tab==="access"&&data.owner&&<section className="panel-section"><h2>Administradores autorizados</h2>{data.administrators.length?data.administrators.map(m=><AccessRow key={m.id} org={org} {...m}/>):<p className="panel-help">Nenhum administrador ativo.</p>}</section>}</div>;
}
