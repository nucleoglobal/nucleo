"use client";
import {useActionState} from "react";
import {directoryContact} from "./actions";
export function DirectoryContact({org,name,registered,loggedIn}:{org:string;name:string;registered:boolean;loggedIn:boolean}){
 const [state,action,pending]=useActionState(directoryContact,{ok:false,message:""});
 const next=encodeURIComponent("profissionais/"+org);
 return <section className="detail-info directory-contact" id="contato"><h2>Entre em contato</h2>{!registered?<><p>Entre em sua conta para solicitar atendimento de {name}.</p><a className="panel-primary" href={(loggedIn?"/conta":"/entrar")+"?next="+next}>{loggedIn?"Completar perfil":"Entrar e solicitar contato"}</a></>:<form action={action}><input type="hidden" name="org" value={org}/><label className="panel-field">Interesse<select name="purpose"><option value="sale">Comprar ou vender imóvel</option><option value="rent">Locação</option></select></label><label className="panel-field">Telefone ou e-mail<input name="contact" required minLength={3} maxLength={180} placeholder="Seu contato"/></label><label className="crm-check"><input type="checkbox" name="consent" required/> Autorizo o envio do meu contato para {name} responder a esta solicitação.</label><button className="panel-primary" disabled={pending||state.ok}>{pending?"Enviando…":state.ok?"Solicitação registrada":"Solicitar atendimento"}</button>{state.message&&<p role="status">{state.message}</p>}</form>}</section>
}
