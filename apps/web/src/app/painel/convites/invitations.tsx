"use client";
import {useActionState,type ReactNode} from "react";
import {invitationAction} from "./actions";
import {roleLabels} from "../../../lib/panel";
export type Incoming={id:string;organization:string;role:string;expires_at:string};
export type Outgoing={id:string;email:string;role:string;state:string;expires_at:string};
function InviteForm({op,id,org,children,label}:{op:string;id?:string;org?:string;children?:ReactNode;label:string}){
 const [state,action,pending]=useActionState(invitationAction,{message:""});
 return <form className="panel-form" action={action}><input type="hidden" name="op" value={op}/>{id&&<input type="hidden" name="id" value={id}/ >}{org&&<input type="hidden" name="org" value={org}/>}<fieldset disabled={pending}>{children}<button className="panel-primary">{pending?"Aguarde…":label}</button></fieldset>{state.message&&<p role="status" className={"panel-feedback"+(state.success?" success":"")}>{state.message}</p>}</form>;
}
export function InviteAdmin({org,items}:{org:string;items:Outgoing[]}){
 const labels:Record<string,string>={pending:"Pendente",accepted:"Aceito",revoked:"Cancelado",expired:"Expirado"};
 return <><section className="panel-section"><h2>Convidar membro</h2><p className="panel-help">Válido por 7 dias. Somente a conta com o e-mail confirmado poderá aceitar. Nesta versão, compartilhe a orientação de acesso diretamente com o membro.</p><InviteForm op="invite" org={org} label="Criar convite"><label className="panel-field">E-mail<input type="email" name="email" maxLength={254} required placeholder="corretor@exemplo.com"/></label><label className="panel-field">Cargo<select name="role" defaultValue="agent">{Object.entries(roleLabels).filter(([key])=>key!=="owner").map(([key,label])=><option value={key} key={key}>{label}</option>)}</select></label></InviteForm></section><section className="panel-section"><h2>Convites recentes</h2>{items.length===0&&<p className="panel-help">Nenhum convite criado.</p>}{items.map(item=><article className="panel-listing" key={item.id}><div className="listing-line"><div><h3>{item.email}</h3><p>{roleLabels[item.role]} · validade até {new Date(item.expires_at).toLocaleDateString("pt-BR",{timeZone:"America/Sao_Paulo"})}</p></div><span className="listing-status">{labels[item.state]}</span></div>{item.state==="pending"&&<InviteForm op="revoke" id={item.id} org={org} label="Cancelar convite"/>}</article>)}</section></>;
}
export function IncomingInvites({items}:{items:Incoming[]}){
 if(!items.length)return null;
 return <section className="account-invites"><h2>Convites de equipe</h2>{items.map(item=><article className="panel-listing" key={item.id}><h3>{item.organization}</h3><p className="panel-help">Cargo: {roleLabels[item.role]} · validade até {new Date(item.expires_at).toLocaleDateString("pt-BR",{timeZone:"America/Sao_Paulo"})}</p><InviteForm op="accept" id={item.id} label="Aceitar convite"/></article>)}</section>;
}
