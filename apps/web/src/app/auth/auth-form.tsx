"use client";
import {useActionState,useState} from "react";
import {accountKinds,isAccountKind,type AccountKind} from "../../lib/auth/registration";
import {login,signup,completeRegistration} from "./actions";

export function AuthForm({mode,configured,initial,confirmationError=false}:{mode:"login"|"signup"|"complete";configured:boolean;initial?:{name?:string;kind?:string;organization?:string};confirmationError?:boolean}) {
  const [kind,setKind]=useState<AccountKind>(isAccountKind(initial?.kind)?initial.kind:"consumer");
  const [state,action,pending]=useActionState(mode==="login"?login:mode==="signup"?signup:completeRegistration,{message:""});
  const signupMode=mode==="signup",personal=mode!=="login";
  const title=mode==="login"?"Entre na sua conta":signupMode?"Crie sua conta":"Complete seu perfil";
  return <><h2>{title}</h2>
    {!configured&&<p className="auth-message" role="status">A autenticação local está em configuração. Os campos serão liberados após a conexão.</p>}
    {confirmationError&&<p className="auth-message" role="alert">Não foi possível confirmar o e-mail. Utilize o link mais recente no mesmo navegador em que realizou o cadastro.</p>}
    {state.message&&<p className={"auth-message"+(state.success?" auth-success":"")} role="status">{state.message}</p>}
    {state.success&&<a className="auth-mail-link" href="http://127.0.0.1:54324" target="_blank" rel="noreferrer">Abrir caixa de e-mails de teste ↗</a>}
    {!state.success&&<form action={action} className="auth-form">
      <fieldset disabled={!configured||pending}>
        {personal&&<><legend>Como você quer usar o Núcleo?</legend><div className="account-kind-options">{accountKinds.map(option=><label className={"account-kind"+(kind===option.value?" selected":"")} key={option.value}><input type="radio" name="kind" value={option.value} checked={kind===option.value} onChange={()=>setKind(option.value)}/><span><strong>{option.label}</strong><small>{option.description}</small></span></label>)}</div>
          <label>Nome completo<input name="name" autoComplete="name" defaultValue={initial?.name} minLength={2} maxLength={120} required placeholder="Seu nome"/></label>
          {kind==="company"&&<label>Nome da imobiliária<input name="organization" defaultValue={initial?.organization} minLength={2} maxLength={160} required placeholder="Nome comercial"/></label>}
        </>}
        {mode!=="complete"&&<><label>E-mail<input name="email" type="email" autoComplete="email" maxLength={254} required placeholder="voce@exemplo.com"/></label>
          <label>Senha<input name="password" type="password" autoComplete={signupMode?"new-password":"current-password"} minLength={signupMode?12:1} maxLength={128} required placeholder={signupMode?"Pelo menos 12 caracteres":"Sua senha"}/></label>
          {signupMode&&<label>Repita a senha<input name="confirm" type="password" autoComplete="new-password" minLength={12} maxLength={128} required placeholder="Confirme sua senha"/></label>}
        </>}
        {personal&&kind!=="consumer"&&<p className="auth-note">Seu espaço profissional ficará pendente de validação do CRECI. O cadastro não libera a publicação de anúncios.</p>}
        <button className="auth-primary" type="submit">{pending?"Aguarde…":mode==="login"?"Entrar":signupMode?"Criar conta":"Concluir perfil"}</button>
      </fieldset>
    </form>}
    {mode!=="complete"&&<p className="auth-switch">{mode==="login"?"Ainda não tem conta?":"Já tem conta?"} <a href={mode==="login"?"/cadastro":"/entrar"}>{mode==="login"?"Cadastre-se":"Entrar"}</a></p>}
  </>;
}
