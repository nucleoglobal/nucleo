"use client";
import {useActionState,type ReactNode} from "react";
import {enroll,login,logout,verify,type State} from "./actions";
const initial:State={message:""};
export function ControlBrand(){return <div className="brand"><span className="brand-mark"><i/><i/><i/></span><span>núcleo<span className="dot">.</span><small>control</small></span></div>;}
export function AuthShell({children}:{children:ReactNode}){
 return <main className="auth-layout"><aside className="auth-identity"><ControlBrand/><div className="auth-art" aria-hidden="true"><i/><i/><i/><span/></div><div className="identity-copy"><h1>Controle da plataforma.</h1><p>Administração restrita. Acesso exclusivo a identidades autorizadas.</p></div></aside><section className="auth-content">{children}</section></main>;
}
export function LoginForm({configured}:{configured:boolean}){
 const [state,action,pending]=useActionState(login,initial);
 return <><h2>Acesso administrativo</h2><p className="muted">Use a conta exclusiva do Núcleo Control.</p>{!configured&&<p className="message">Configure a conexão local para continuar.</p>}<form action={action}><fieldset disabled={pending||!configured}><label>E-mail administrativo<input type="email" name="email" autoComplete="username" required maxLength={254}/></label><label>Senha<input type="password" name="password" autoComplete="current-password" required maxLength={128}/></label><button className="primary">{pending?"Verificando…":"Entrar"}</button></fieldset>{state.message&&<p className="message" role="alert">{state.message}</p>}</form><p className="muted fine">Não existe cadastro público de administradores.</p></>;
}
function VerifyForm({factor,enrollment}:{factor:string;enrollment?:State["enrollment"]}){
 const [state,action,pending]=useActionState(verify,{message:"",enrollment});
 return <form action={action}><fieldset disabled={pending}><input type="hidden" name="factor" value={factor}/><label>Código do autenticador<input name="code" required inputMode="numeric" autoComplete="one-time-code" minLength={6} maxLength={6} pattern="[0-9]{6}" placeholder="000000"/></label><button className="primary">{pending?"Validando…":"Verificar e continuar"}</button></fieldset>{state.message&&<p className="message" role="alert">{state.message}</p>}</form>;
}
export function MfaForm({factors}:{factors:{id:string;name:string}[]}){
 const [state,action,pending]=useActionState(enroll,initial);
 const enrollment=state.enrollment;
 return <><h2>Verificação em duas etapas</h2><p className="muted">{factors.length?"Informe o código de seis dígitos do seu aplicativo autenticador.":"Configure um aplicativo autenticador antes de acessar o painel."}</p>
 {factors.length?factors.map(f=><div key={f.id}><p className="fine muted">{f.name}</p><VerifyForm factor={f.id}/></div>):enrollment?<><div className="qr-box"><img src={enrollment.qr} alt="QR code para cadastrar no aplicativo autenticador" width={170} height={170}/></div><details><summary>Inserir chave manualmente</summary><p className="secret">{enrollment.secret}</p></details><VerifyForm key={enrollment.id} factor={enrollment.id} enrollment={enrollment}/></>:<form action={action}><button className="primary" disabled={pending}>{pending?"Configurando…":"Configurar autenticador"}</button>{state.message&&<p className="message" role="alert">{state.message}</p>}</form>}
 <form action={logout}><button className="secondary">Sair</button></form></>;
}
