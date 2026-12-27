"use client";
import {useActionState} from "react";
import {requestPasswordRecovery,resetPassword} from "./actions";
export function RecoveryForm({reset=false,localMail=false}:{reset?:boolean;localMail?:boolean}){
 const [state,action,pending]=useActionState(reset?resetPassword:requestPasswordRecovery,{message:""});
 return <><h2>{reset?"Crie uma nova senha":"Recupere seu acesso"}</h2>
 {state.message&&<p role="status" className={"auth-message"+(state.success?" auth-success":"")}>{state.message}</p>}
 {state.success&&localMail&&<a className="auth-mail-link" href="http://127.0.0.1:54324" target="_blank" rel="noreferrer">Abrir caixa de e-mails de teste</a>}
 {!state.success&&<form action={action} className="auth-form"><fieldset disabled={pending}>
 {reset?<><label>Nova senha<input name="password" type="password" autoComplete="new-password" minLength={12} maxLength={128} required/></label><label>Confirme a nova senha<input name="confirm" type="password" autoComplete="new-password" minLength={12} maxLength={128} required/></label></>:<label>E-mail<input name="email" type="email" autoComplete="email" maxLength={254} required placeholder="voce@exemplo.com"/></label>}
 <button className="auth-primary" type="submit">{pending?"Aguarde…":reset?"Salvar nova senha":"Enviar link de recuperação"}</button>
 </fieldset></form>}
 <p className="auth-switch"><a href="/entrar">Voltar para entrar</a>{reset&&<> · <a href="/recuperar-senha">Solicitar novo link</a></>}</p></>;
}
