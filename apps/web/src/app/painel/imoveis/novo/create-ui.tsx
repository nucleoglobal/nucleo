"use client";
import {NotificationBell} from "../../notificacoes/notification-bell";
import {useActionState,useEffect,useState,startTransition} from "react";
import {createProperty} from "./actions";
import type {DescriptionBalance} from "../../../../lib/listing-description";
import {BasicFields,PropertyFields,PropertyNav,PropertySection} from "../property-fields";
export function CreatePropertyUI({org,name,balance}:{org:string;name:string;balance:DescriptionBalance|null}){
 const [theme,setTheme]=useState("dark");
 const [state,action,pending]=useActionState(createProperty,{message:""});
 useEffect(()=>{const t=localStorage.getItem("nucleo-theme");if(t==="light"||t==="dark")setTheme(t);},[]);
 return <main className="portal intake-page" data-theme={theme}><header className="topbar"><a className="brand" href="/" aria-label="Núcleo, início">núcleo<span className="brand-dot">.</span></a><div className="notification-topbar-actions"><a className="panel-secondary" href={"/painel?org="+org+"&tab=inventory"}>Voltar aos imóveis</a><NotificationBell org={org}/></div></header>
 <div className="intake-container property-workspace"><div className="property-header"><div><p className="panel-breadcrumb">{name} / Imóveis / Novo imóvel</p><h1>Cadastrar imóvel</h1><p>Preencha a ficha e salve como rascunho. A publicação é uma etapa separada.</p></div><span className="listing-status">Rascunho privado</span></div>
 <div className="property-layout"><aside className="property-aside"><PropertyNav create/><p className="panel-help">* Campos obrigatórios para salvar a ficha completa.</p></aside><form className="property-form" onSubmit={e=>{e.preventDefault();const submitter=(e.nativeEvent as SubmitEvent).submitter as HTMLButtonElement|null;const basic=submitter?.value==="yes";if(basic&&!window.confirm("Salvar apenas a identificação? As demais informações preenchidas nesta página não serão salvas."))return;const data=new FormData(e.currentTarget);if(basic)data.set("basic","yes");startTransition(()=>action(data));}}>
 <input type="hidden" name="org" value={org}/><fieldset disabled={pending}><BasicFields/><PropertyFields descriptionConfig={{org,listing:null,balance}}/><PropertySection id="fotos" title="Fotografias" description="Até 25 fotos, com otimização automática de cada imagem."><div className="property-photo-placeholder"><span className="photo-plus" aria-hidden="true">+</span><div><strong>Adicione as fotos após salvar a ficha</strong><p>O próximo passo abre diretamente a galeria do imóvel.</p></div></div></PropertySection>
 <div className="property-save"><div><strong>Salvar imóvel</strong><p>O imóvel não será publicado automaticamente.</p></div><div className="property-actions"><button type="submit" name="basic" value="yes" formNoValidate className="panel-secondary">Salvar apenas identificação</button><button className="panel-primary" type="submit">{pending?"Salvando…":"Salvar e adicionar fotos"}</button></div></div></fieldset>{state.message&&<p className="panel-feedback property-error" role="alert">{state.message}</p>}</form></div></div></main>;
}
