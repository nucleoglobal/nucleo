"use client";
import {useActionState,useEffect,useState,startTransition,type ReactNode} from "react";
import {intakeAction} from "./actions";
import {PhotoUpload} from "./photo-upload";
import {photoSlots,type Intake} from "../../../../lib/intake";
import {money,categoryLabels} from "../../../../lib/panel";
import {PropertyFields,PropertyNav,PropertySection} from "../property-fields";
function DeletePhoto({id,slot}:{id:string;slot:string}){
 const [state,action,pending]=useActionState(intakeAction,{message:""});
 return <form action={action}><input type="hidden" name="id" value={id}/><input type="hidden" name="op" value="delete"/><input type="hidden" name="slot" value={slot}/><button className="panel-secondary" disabled={pending}>{pending?"Removendo…":"Remover"}</button>{state.message&&!state.success&&<p className="panel-feedback" role="alert">{state.message}</p>}</form>;
}
function EditFields({data}:{data:Intake}){
 const [state,action,pending]=useActionState(intakeAction,{message:""});
 return <form className="property-form" onSubmit={e=>{e.preventDefault();const f=new FormData(e.currentTarget);startTransition(()=>action(f));}}><input type="hidden" name="id" value={data.id}/><input type="hidden" name="op" value="save"/><input type="hidden" name="revision" value={data.details?.revision??0}/><fieldset disabled={pending}><PropertyFields details={data.details}/><div className="property-save"><div><strong>Salvar informações</strong><p>Atualize a ficha antes de solicitar a publicação.</p></div><button className="panel-primary" type="submit">{pending?"Salvando…":"Salvar informações"}</button></div></fieldset>{state.message&&<p role="status" className={"panel-feedback"+(state.success?" success":" property-error")}>{state.message}</p>}</form>;
}
export function IntakeUI({data,slots,photoError,releasePanel}:{data:Intake;slots:string[];photoError:boolean;releasePanel:ReactNode}){
 const [theme,setTheme]=useState<"dark"|"light">("dark");
 useEffect(()=>{const stored=localStorage.getItem("nucleo-theme");if(stored==="dark"||stored==="light")setTheme(stored);},[]);
 const d=data.details;
 return <main className="portal intake-page" data-theme={theme}><header className="topbar"><a className="brand" href="/">núcleo<span className="brand-dot">.</span></a><a className="panel-secondary" href={"/painel?org="+data.organization_id+"&tab=inventory"}>Voltar aos imóveis</a></header><div className="intake-container property-workspace">
 <div className="property-header"><div><p className="panel-breadcrumb">Imóveis / Ficha profissional</p><h1>{data.title}</h1><p>{categoryLabels[data.category as keyof typeof categoryLabels]} · {data.purpose==="sale"?"Venda":"Locação"}</p></div><div className="property-price"><strong>{money(data.price_cents)}</strong><a className="panel-detail-link" href={"/painel?org="+data.organization_id+"&tab=inventory"}>Gerenciar valor ↗</a></div></div>
 <div className="property-layout"><aside className="property-aside"><PropertyNav release/><div className="property-summary"><strong>Informações privadas</strong><p>O endereço completo fica protegido. A descrição e as fotos cadastradas ficam públicas quando você publicar.</p></div></aside><div className="property-main">
 {data.can_edit?<EditFields key={data.details?.revision??0} data={data}/>:<fieldset disabled className="property-readonly"><PropertyFields details={d}/></fieldset>}
 <PropertySection id="fotos" title="Fotografias" description={slots.length+" de "+photoSlots.length+" fotos · Até 5 MB por imagem processada."}>{photoError?<p role="alert">Não foi possível consultar as fotografias.</p>:<><div className="intake-photos">{slots.map(slot=><article key={slot}><img alt={"Fotografia "+slot+" do imóvel"} src={"/painel/imoveis/"+data.id+"/foto/"+slot} loading="lazy"/><div className="property-photo-caption"><span>Foto {slot}</span>{data.can_edit&&<DeletePhoto id={data.id} slot={slot}/>}</div></article>)}</div>{data.can_edit&&slots.length<photoSlots.length&&<PhotoUpload id={data.id} slots={slots}/>}</>}</PropertySection>
 <div id="publicacao">{releasePanel}</div>
 </div></div></div></main>;
}
