import {authReturnTarget} from "../../lib/auth/config";
import {ProfileUI} from "./profile-ui";
import type {ProfileNameStatus} from "../../lib/profile";
import {redirect} from "next/navigation";
import {authClient} from "../../lib/auth/server";
import {AuthShell} from "../auth/auth-shell";
import {AuthForm} from "../auth/auth-form";
import {logout} from "../auth/actions";
import {IncomingInvites,type Incoming} from "../painel/convites/invitations";
import {roleLabels,type Org} from "../../lib/panel";
import {isCredentialState,professionalStatus} from "../../lib/verification";
import {isAccountKind,accountKinds} from "../../lib/auth/registration";
export const dynamic="force-dynamic";
export default async function Page({searchParams}:{searchParams:Promise<{saida?:string;next?:string}>}) {
  const query=await searchParams;
  const client=await authClient();
  if(!client) redirect("/entrar");
  const {data:{user},error}=await client.auth.getUser();
  if(error||!user||!user.email_confirmed_at) redirect("/entrar");
  const registration=await client.rpc("nucleo_my_registration");
  const signout=<>{query.saida==="erro"&&<p role="alert" className="auth-message">Não foi possível encerrar a sessão. Tente novamente.</p>}<form action={logout}><button className="auth-secondary">Sair da conta</button></form></>;
  if(registration.error) return <AuthShell title="Minha conta" description="Sua sessão foi autenticada."><p role="alert">Não foi possível consultar seu perfil. Verifique se as migrações do banco foram aplicadas.</p>{signout}</AuthShell>;
  const profile=registration.data;
  if(!profile) return <AuthShell title="Bem-vindo ao Núcleo." description="Confirme os dados para ativar seu perfil."><AuthForm next={authReturnTarget(query.next)} mode="complete" configured initial={{name:typeof user.user_metadata.display_name==="string"?user.user_metadata.display_name:"",kind:typeof user.user_metadata.account_preference==="string"?user.user_metadata.account_preference:"",organization:typeof user.user_metadata.organization_preference==="string"?user.user_metadata.organization_preference:""}}/>{signout}</AuthShell>;
  const [invitations,orgResult,profileResult]=await Promise.all([client.rpc("nucleo_my_invitations"),client.rpc("nucleo_my_organizations"),client.rpc("nucleo_profile_name_status")]);
  const organizations=(!orgResult.error&&Array.isArray(orgResult.data)?orgResult.data:[]) as Org[];
  const credentials=await Promise.all(organizations.map(async org=>{
   if(org.role!=="owner")return {org,status:null};
   const result=await client.rpc("nucleo_verification_status",{p_org:org.id});
   return {org,status:professionalStatus(!result.error&&isCredentialState(result.data?.state)?result.data.state:null,org)};
  }));
  const kind=isAccountKind(profile.kind)?accountKinds.find(k=>k.value===profile.kind):null;
  return <AuthShell title="Minha conta" description="Gerencie seu acesso ao Núcleo.">{!profileResult.error&&profileResult.data?<ProfileUI profile={profileResult.data as ProfileNameStatus}/>:<h2>Olá, {String(profile.name)}</h2>}<div className="auth-account-info"><p>Perfil: <strong>{kind?.label??"Perfil cadastrado"}</strong></p><p>E-mail: {user.email}</p><p className="auth-success">E-mail confirmado</p>{credentials.length>0&&<div className="account-credentials"><h3>Vínculos profissionais</h3>{credentials.map(({org,status})=><article key={org.id} className={"account-credential"+(status?" verification-tone-"+status.tone:"")}><div><strong>{org.name}</strong><p>{status?<><span className="status-dot" aria-hidden="true"/>{status.title}</>:roleLabels[org.role]??org.role}</p></div>{status?<a className="panel-detail-link" href={"/painel/verificacao?org="+org.id}>{status.link} ↗</a>:<a className="panel-detail-link" href={"/painel?org="+org.id}>Acessar painel</a>}</article>)}</div>}{orgResult.error?<p className="auth-note" role="status">Não foi possível consultar seus vínculos profissionais.</p>:!credentials.length&&profile.kind!=="consumer"?<p className="auth-note">Nenhum vínculo profissional ativo ou pendente encontrado.</p>:null}</div>{invitations.error?<p className="auth-note">Não foi possível consultar convites.</p>:<IncomingInvites items={invitations.data as Incoming[]}/>}<a className="auth-primary auth-link-button" href="/painel">Acessar painel profissional</a><a className="auth-secondary auth-link-button" href="/conta/reputacao">Avaliações de atendimento</a><a className="auth-secondary auth-link-button" href="/avaliar">Minhas avaliações de imóveis</a><a className="auth-secondary auth-link-button" href="/">Explorar o portal</a>{signout}</AuthShell>;
}
