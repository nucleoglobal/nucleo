"use client";
import {useEffect,useState} from "react";
import {providers,type Provider} from "../../../lib/integrations";
import {integrationSpecs,integrationTestPath,integrationTestEvent,type IntegrationTestKind} from "../../../lib/integration-test";

function Endpoint({org,provider,kind,label,description,origin}:{org:string;provider:Provider;kind:IntegrationTestKind;label:string;description:string;origin:string}){
  const path=integrationTestPath(org,provider,kind);
  const [message,setMessage]=useState(""),[testing,setTesting]=useState(false);
  async function copy(){
    try{await navigator.clipboard.writeText(origin+path);setMessage("Link copiado.");}
    catch{setMessage("Selecione o endereço e copie manualmente.");}
  }
  async function test(){
    if(kind==="xml")return;
    setTesting(true);setMessage("");
    try{
      const response=await fetch(path,{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify(integrationTestEvent(kind)),cache:"no-store"});
      if(!response.ok)throw new Error();
      const result=await response.json();
      if(result.received!==true||result.mode!=="test"||result.persisted!==false)throw new Error();
      setMessage("Recebimento de teste confirmado. Nenhum dado foi gravado.");
    }catch{setMessage("Não foi possível confirmar o teste. Confira sua sessão e tente novamente.");}
    finally{setTesting(false);}
  }
  return <div className="integration-endpoint">
    <div><strong>{label}</strong><p className="panel-help">{description}</p></div>
    <div className="integration-endpoint-actions">
      <input type="text" aria-label={label} readOnly value={origin+path} onFocus={event=>event.currentTarget.select()}/>
      <button type="button" className="panel-secondary" disabled={!origin} onClick={copy}>Copiar link</button>
      {kind==="xml"?<a className="panel-secondary" href={path} target="_blank" rel="noopener noreferrer">Abrir XML</a>:<button type="button" className="panel-secondary" onClick={test} disabled={testing}>{testing?"Testando…":"Testar recepção"}</button>}
    </div>
    {message&&<p className="panel-help" role="status">{message}</p>}
  </div>;
}
export function ChannelConnection({org,provider,close}:{org:string;provider:Provider;close:()=>void}){
  const [origin,setOrigin]=useState("");
  useEffect(()=>setOrigin(window.location.origin),[]);
  const spec=integrationSpecs[provider];
  return <section className="integration-editor integration-connection">
    <div className="panel-section-heading"><div><h3>{providers[provider]} — Integração</h3><span className="integration-offline">Ambiente de teste · Não homologado</span></div><button type="button" className="panel-secondary" onClick={close}>Fechar</button></div>
    <div className="integration-connection-meta"><div><small>Formato de publicação</small><strong>{spec.format}</strong></div><div><small>Conexão externa</small><strong>Desativada</strong></div>{spec.docs&&<a className="panel-secondary" href={spec.docs} target="_blank" rel="noopener noreferrer">Documentação técnica</a>}</div>
    <p className="panel-help">Estes endereços exigem login autorizado. São para testes internos do Núcleo, não para cadastro no portal. O endereço público será liberado após homologação.</p>
    {spec.xml?<Endpoint org={org} provider={provider} kind="xml" label="Feed XML — amostra" description="Prévia estrutural com imóvel fictício. Não exporta sua carteira." origin={origin}/>:<div className="integration-endpoint"><strong>Feed de publicação</strong><p className="panel-help">Aguardando a especificação oficial do Imovelweb para gerar o XML correto.</p></div>}
    <Endpoint org={org} provider={provider} kind="leads" label="Recebimento de leads — teste" description="Verifica a resposta do Núcleo a um evento fictício. Não cria leads no CRM." origin={origin}/>
    {spec.group&&<Endpoint org={org} provider={provider} kind="relatorio" label="Recebimento de relatório — teste" description="Verifica a resposta a um evento fictício de sincronização." origin={origin}/>}
  </section>;
}
