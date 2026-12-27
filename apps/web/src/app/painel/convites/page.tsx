import {redirect} from "next/navigation";
import {authClient} from "../../../lib/auth/server";
import {isUuid} from "../../../lib/panel";
import {AuthShell} from "../../auth/auth-shell";
import {InviteAdmin,type Outgoing} from "./invitations";
export const dynamic="force-dynamic";
export default async function Page({searchParams}:{searchParams:Promise<{org?:string}>}){
 const client=await authClient();if(!client)redirect("/entrar");
 const {data:{user},error}=await client.auth.getUser();if(error||!user?.email_confirmed_at)redirect("/entrar");
 const {org}=await searchParams;if(!isUuid(org))redirect("/painel");
 const result=await client.rpc("nucleo_org_invitations",{p_org:org});
 return <AuthShell professional title="Convites de equipe" description="Amplie sua operação com acesso individual e controlado.">{result.error?<p role="alert">Convites indisponíveis para sua conta.</p>:<InviteAdmin org={org} items={result.data as Outgoing[]}/>}<a className="auth-secondary auth-link-button" href={"/painel?org="+org}>Voltar ao painel</a></AuthShell>;
}
