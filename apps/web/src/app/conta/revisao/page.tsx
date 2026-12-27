import {redirect} from "next/navigation";
import {authClient} from "../../../lib/auth/server";
import {isUuid} from "../../../lib/panel";
import type {ProfileNameReview} from "../../../lib/profile";
import {AuthShell} from "../../auth/auth-shell";
import {ReviewUI} from "./review-ui";
export const dynamic="force-dynamic";
export default async function Page({searchParams}:{searchParams:Promise<{org?:string;request?:string}>}){
 const {org,request}=await searchParams;if(!isUuid(org)||!isUuid(request))redirect("/painel");
 const client=await authClient();if(!client)redirect("/entrar");
 const {data:{user},error}=await client.auth.getUser();if(error||!user?.email_confirmed_at)redirect("/entrar");
 const r=await client.rpc("nucleo_profile_name_review",{p_org:org,p_request:request});
 return <AuthShell professional title="Alteração de nome" description="Revisão de perfil profissional.">{r.error||!r.data?<p role="alert">Solicitação indisponível para este perfil.</p>:<ReviewUI org={org} request={r.data as ProfileNameReview}/>}<a className="auth-secondary auth-link-button" href={"/painel?org="+org}>Voltar ao painel</a></AuthShell>;
}
