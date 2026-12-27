"use client";
import {useActionState,useState} from "react";
import {formatNumericEntry} from "../../lib/number-format";
import {submitCredit} from "./actions";
export function CreditForm({kind,registered,loggedIn}:{kind:"financing"|"equity";registered:boolean;loggedIn:boolean}){
 const [state,action,pending]=useActionState(submitCredit,{ok:false,message:""});
 const [property,setProperty]=useState(""),[amount,setAmount]=useState("");
 const next=encodeURIComponent(kind==="financing"?"credito/financiamento":"credito/garantia");
 return <section className="credit-intake" id="solicitar">
  <h2>{kind==="financing"?"Consulte seu financiamento":"Solicite uma análise de crédito"}</h2>
  {state.ok?<p role="status" className="credit-success">{state.message}</p>:!registered?<><p>Entre ou crie sua conta para enviar a solicitação à equipe do Núcleo.</p><a className="panel-primary" href={(loggedIn?"/conta":"/entrar")+"?next="+next}>{loggedIn?"Completar cadastro":"Entrar na minha conta"}</a>{!loggedIn&&<a className="panel-secondary" href={"/cadastro?next="+next}>Criar conta</a>}</>:<form action={action}>
   <input type="hidden" name="kind" value={kind}/>
   <label className="panel-field">Telefone / WhatsApp<input name="phone" type="tel" required autoComplete="tel-national" maxLength={20} placeholder="(41) 99999-9999"/></label>
   <label className="panel-field">Cidade do imóvel<input name="city" required maxLength={120} placeholder="Curitiba, PR"/></label>
   <label className="panel-field">Valor estimado do imóvel (R$)<input name="property" required inputMode="decimal" value={property} maxLength={18} onChange={e=>setProperty(formatNumericEntry(e.target.value))} placeholder="500.000"/></label>
   <label className="panel-field">{kind==="financing"?"Valor da entrada (R$)":"Crédito pretendido (R$)"}<input name="amount" required inputMode="decimal" value={amount} maxLength={18} onChange={e=>setAmount(formatNumericEntry(e.target.value))} placeholder={kind==="financing"?"100.000":"150.000"}/></label>
   {kind==="equity"&&<label className="panel-field">Finalidade<select name="goal" required defaultValue=""><option value="" disabled>Selecione</option>{["Construção ou reforma","Viagem","Investimento no negócio","Organização de dívidas","Outros projetos"].map(v=><option key={v}>{v}</option>)}</select></label>}
   <label className="credit-consent"><input type="checkbox" name="consent" required/> <span>Autorizo o Núcleo a usar os dados da solicitação para entrar em contato comigo sobre esta operação.</span></label>
   {state.message&&<p role="alert" className="inline-notice">{state.message}</p>}
   <button type="submit" className="panel-primary" disabled={pending}>{pending?"Enviando…":"Solicitar atendimento"}</button>
  </form>}
  <small>O envio não representa aprovação de crédito, proposta de juros ou contratação.</small>
 </section>;
}
