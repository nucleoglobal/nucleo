import {redirect} from "next/navigation";
import {authClient} from "../../../lib/auth/server";
import {AuthShell} from "../../auth/auth-shell";
import {MyReputationUI} from "../../reputacao/reputation-ui";
import {reputationPage,type MyReputation} from "../../../lib/reputation";
export const dynamic="force-dynamic";
export default async function Page({searchParams}:{searchParams:Promise<{page?:string}>}){
 const page=reputationPage((await searchParams).page),client=await authClient();
 if(!client)redirect("/entrar");
 const {data:{user}}=await client.auth.getUser();if(!user?.email_confirmed_at)redirect("/entrar");
 const r=await client.rpc("nucleo_reputation_mine",{p_page:page});
 return <AuthShell title="Avalie seu atendimento" description="Compartilhe sua experiência com as imobiliárias e profissionais que o atenderam.">{r.error?<p role="alert">Não foi possível consultar suas avaliações.</p>:<MyReputationUI data={r.data as MyReputation} page={page}/>}<a className="auth-secondary auth-link-button" href="/conta">Voltar à minha conta</a></AuthShell>;
}
