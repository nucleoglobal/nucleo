import {redirect} from "next/navigation";
import {authClient} from "../../../lib/auth/server";
import {isUuid,type Org} from "../../../lib/panel";
import {type Verification} from "../../../lib/verification";
import {AuthShell} from "../../auth/auth-shell";
import {VerificationUI} from "./verification-ui";
export const dynamic="force-dynamic";
export default async function Page({searchParams}:{searchParams:Promise<{org?:string}>}){
 const client=await authClient();if(!client)redirect("/entrar");
 const {data:{user},error}=await client.auth.getUser();if(error||!user?.email_confirmed_at)redirect("/entrar");
 const {org}=await searchParams;if(!isUuid(org))redirect("/painel");
 const organizations=await client.rpc("nucleo_my_organizations");
 if(organizations.error||!Array.isArray(organizations.data)||!(organizations.data as Org[]).some(o=>o.id===org&&o.role==="owner"))redirect("/painel");
 const result=await client.rpc("nucleo_verification_status",{p_org:org});
 return <AuthShell professional title="Confiança profissional" description="Validação do anunciante antes da liberação de anúncios.">{result.error?<p role="alert">Validação indisponível para esta organização.</p>:<VerificationUI org={org} data={result.data as Verification}/>}<a className="auth-secondary auth-link-button" href={"/painel?org="+org}>Voltar ao painel</a></AuthShell>;
}
