"use client";
import {useActionState,type ReactNode} from "react";
import {verificationAction} from "./actions";
import {credentialLabels,type Verification,type Release} from "../../../lib/verification";
import {states} from "../../../lib/intake";
function Form({op,id,label,children}:{op:string;id:string;label:string;children?:ReactNode}){
 const [state,action,pending]=useActionState(verificationAction,{message:""});
 return <form className="panel-form" action={action}><input type="hidden" name="op" value={op}/><input type="hidden" name="id" value={id}/><fieldset disabled={pending}>{children}<button className="panel-primary">{pending?"Aguarde…":label}</button></fieldset>{state.message&&<p role="status" className={"panel-feedback"+(state.success?" success":"")}>{state.message}</p>}</form>;
}
function Field({label,children}:{label:string;children:ReactNode}){return <label className="panel-field">{label}{children}</label>}
export function VerificationUI({org,data}:{org:string;data:Verification}){
 return <><h2>Validação profissional</h2><p className="listing-status">{credentialLabels[data.state]}</p><p className="panel-help">A análise deve confirmar a titularidade, situação do registro e, para imobiliárias, representação e CNPJ. Informar o número sozinho não concede habilitação.</p>{data.creci&&<p className="panel-help">CRECI informado: {data.creci} · {data.uf}</p>}{data.can_submit&&<Form id={org} op="submit" label="Solicitar verificação"><Field label="Número do CRECI"><input name="creci" required maxLength={30} placeholder={data.kind==="company"?"Registro jurídico":"Registro profissional"}/></Field><Field label="UF do registro"><select name="uf" defaultValue="PR">{states.map(s=><option key={s}>{s}</option>)}</select></Field>{data.kind==="company"&&<Field label="CNPJ"><input name="cnpj" required inputMode="text" maxLength={18} placeholder="00.000.000/0000-00"/></Field>}<p className="panel-help">A consulta oficial automatizada ainda não está conectada. Não envie documentos pessoais nesta versão.</p></Form>}</>;
}
export function ReleaseUI({id,org,data,channels,integratedPublish=false}:{id:string;org:string;data:Release;channels?:ReactNode;integratedPublish?:boolean}){
 const labels={none:"Não solicitada",pending_internal:"Aguardando aprovação interna",ready:"Publicado no portal",rejected:"Solicitação rejeitada",stale:"Solicitação desatualizada",moderated:"Retirado pela moderação",inactive:"Imóvel fora de disponibilidade"};
 return <section className="panel-section"><h2>Publicação no portal</h2><p className="listing-status">{labels[data.state]}</p><p className="panel-help">A publicação disponibiliza o anúncio, descrição e fotos no portal. Só haverá aprovação interna se a imobiliária exigir. O endereço completo cadastrado não é exibido automaticamente.</p><div className="release-checks"><span>{data.verified?"✓":"○"} Organização com credencial verificada</span><span>{data.complete?"✓":"○"} Informações do imóvel preenchidas</span><span>{data.allowed?"✓":"○"} Permissão de publicação</span></div>{!data.verified&&<a className="panel-secondary" href={"/painel/verificacao?org="+org}>Consultar validação profissional</a>}
 {channels}
 {!integratedPublish&&data.allowed&&data.verified&&data.complete&&!["ready","pending_internal","moderated","inactive"].includes(data.state)&&<Form id={id} op="release" label={data.mode==="required"?"Solicitar aprovação interna":"Publicar no portal Núcleo"}/>}
 {data.can_decide&&data.request_id&&<Form id={data.request_id} op="decide" label="Registrar decisão"><Field label="Decisão"><select name="decision"><option value="approve">Aprovar</option><option value="reject">Rejeitar</option></select></Field><Field label="Fundamento"><input name="reason" required minLength={3} maxLength={500}/></Field></Form>}
 </section>;
}
