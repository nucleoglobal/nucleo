"use client";
import {NotificationBell} from "../../notificacoes/notification-bell";
import {useActionState,useEffect,useState,startTransition,type ReactNode} from "react";
import type {DescriptionBalance} from "../../../../lib/listing-description";
import {intakeAction} from "./actions";
import {PhotoUpload} from "./photo-upload";
import {photoSlots,type Intake} from "../../../../lib/intake";
import {money,categoryLabels} from "../../../../lib/panel";
import {PropertyFields,PropertyNav,PropertySection} from "../property-fields";
function DeletePhoto({id,slot}:{id:string;slot:string}){
 const [state,action,pending]=useActionState(intakeAction,{message:""});
 return <form action={action}><input type="hidden" name="id" value={id}/><input type="hidden" name="op" value="delete"/><input type="hidden" name="slot" value={slot}/><button className="panel-secondary" disabled={pending}>{pending?"Removendo…":"Remover"}</button>{state.message&&!state.success&&<p className="panel-feedback" role="alert">{state.message}</p>}</form>;
}
function PhotoGallery({id,slots,canEdit}:{id:string;slots:string[];canEdit:boolean}){
 const [order,setOrder]=useState(slots),[state,action,pending]=useActionState(intakeAction,{message:""});
 const dirty=order.join(",")!==slots.join(",");
 function move(i:number,delta:number){setOrder(old=>{const next=[...old];const j=i+delta;if(j>=0&&j<next.length)[next[i],next[j]]=[next[j],next[i]];return next;})}
 return <><div className="intake-photos">{order.map((slot,i)=><article key={slot}><img alt={"Fotografia "+(i+1)+" do imóvel"} src={"/painel/imoveis/"+id+"/foto/"+slot} loading="lazy"/><div className="property-photo-caption"><span>{i===0?"Capa":"Foto "+(i+1)}</span>{canEdit&&!dirty&&<DeletePhoto id={id} slot={slot}/>}</div>{canEdit&&<div className="photo-order-buttons"><button type="button" className="panel-secondary" disabled={i===0||pending} onClick={()=>move(i,-1)} aria-label={"Mover foto "+(i+1)+" para antes"}>←</button><button type="button" className="panel-secondary" disabled={i===order.length-1||pending} onClick={()=>move(i,1)} aria-label={"Mover foto "+(i+1)+" para depois"}>→</button>{i>0&&<button type="button" className="panel-secondary" disabled={pending} onClick={()=>setOrder([slot,...order.filter(s=>s!==slot)])}>Definir capa</button>}</div>}</article>)}</div>{canEdit&&dirty&&<form className="property-actions" action={action}><input type="hidden" name="id" value={id}/><input type="hidden" name="op" value="order"/><input type="hidden" name="expected" value={slots.join(",")}/><input type="hidden" name="slots" value={order.join(",")}/><button className="panel-primary" disabled={pending}>{pending?"Salvando…":"Salvar ordem e capa"}</button><button className="panel-secondary" type="button" disabled={pending} onClick={()=>setOrder(slots)}>Cancelar alteração</button></form>}{state.message&&<p role="status" className="panel-feedback">{state.message}</p>}{canEdit&&slots.length<photoSlots.length&&!dirty&&<PhotoUpload id={id} slots={slots}/>}</>;
}
function EditFields({data,balance}:{data:Intake;balance:DescriptionBalance|null}){
 const [state,action,pending]=useActionState(intakeAction,{message:""});
 return <form className="property-form" onSubmit={e=>{e.preventDefault();const f=new FormData(e.currentTarget);startTransition(()=>action(f));}}><input type="hidden" name="id" value={data.id}/><input type="hidden" name="op" value="save"/><input type="hidden" name="revision" value={data.details?.revision??0}/><fieldset disabled={pending}><PropertyFields details={data.details} descriptionConfig={{org:data.organization_id,listing:data.id,balance}}/><div className="property-save"><div><strong>Salvar informações</strong><p>As alterações autorizadas atualizam o anúncio vigente; mudanças de endereço exigem nova publicação.</p></div><button className="panel-primary" type="submit">{pending?"Salvando…":"Salvar informações"}</button></div></fieldset>{state.message&&<p role="status" className={"panel-feedback"+(state.success?" success":" property-error")}>{state.message}</p>}</form>;
}
export function IntakeUI({data,slots,photoError,releasePanel,managementPanel,ownerAccess,termAccess,balance,mapPanel}:{data:Intake;slots:string[];photoError:boolean;releasePanel:ReactNode;managementPanel:ReactNode;ownerAccess:boolean;termAccess:boolean;balance:DescriptionBalance|null;mapPanel?:ReactNode}){
 const [theme,setTheme]=useState<"dark"|"light">("dark");
 useEffect(()=>{const stored=localStorage.getItem("nucleo-theme");if(stored==="dark"||stored==="light")setTheme(stored);},[]);
 const d=data.details;
 return <main className="portal intake-page" data-theme={theme}><header className="topbar"><a className="brand" href="/" aria-label="Núcleo, início">núcleo<span className="brand-dot">.</span></a><div className="notification-topbar-actions"><a className="panel-secondary" href={"/painel?org="+data.organization_id+"&tab=inventory"}>Voltar aos imóveis</a><NotificationBell org={data.organization_id}/></div></header><div className="intake-container property-workspace">
 <div className="property-header"><div><p className="panel-breadcrumb">Imóveis / Ficha profissional {data.reference_code&&<>· <span className="listing-reference">{data.reference_code}</span></>}</p><h1>{data.title}</h1><p>{categoryLabels[data.category as keyof typeof categoryLabels]} · {data.purpose==="sale"?"Venda":"Locação"}</p></div><div className="property-price"><strong>{money(data.price_cents)}</strong><a className="panel-detail-link" href={"/painel?org="+data.organization_id+"&tab=inventory"}>Gerenciar valor ↗</a></div></div>
 <div className="property-layout"><aside className="property-aside"><PropertyNav release management owner={ownerAccess} terms={termAccess}/><div className="property-summary"><strong>Informações privadas</strong><p>O endereço, a descrição e as fotos ficam públicos após a publicação. O complemento e os dados do proprietário continuam restritos.</p></div></aside><div className="property-main">
 {managementPanel}
 {data.can_edit?<EditFields key={data.details?.revision??0} data={data} balance={balance}/>:<fieldset disabled className="property-readonly"><PropertyFields details={d}/></fieldset>}
 {mapPanel}
 <PropertySection id="fotos" title="Fotografias" description={slots.length+" de "+photoSlots.length+" fotos · Até 5 MB por imagem processada."}>{photoError?<p role="alert">Não foi possível consultar as fotografias.</p>:<PhotoGallery key={slots.join(",")} id={data.id} slots={slots} canEdit={data.can_edit}/>}</PropertySection>
 <div id="publicacao">{releasePanel}</div>
 </div></div></div></main>;
}
