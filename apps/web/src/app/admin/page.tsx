import {redirect,notFound} from "next/navigation";
import {authClient} from "../../lib/auth/server";
import {type ReviewCredential,type DuplicateFlag} from "../../lib/verification";
import {ReviewUI} from "../painel/verificacao/verification-ui";
export const dynamic="force-dynamic";
export default async function Page(){
 const client=await authClient();if(!client)redirect("/entrar");
 const {data:{user},error}=await client.auth.getUser();if(error||!user?.email_confirmed_at)redirect("/entrar");
 const result=await client.rpc("nucleo_review_dashboard");
 if(result.error||!result.data)notFound();
 const data=result.data as {credentials:ReviewCredential[];flags:DuplicateFlag[]};
 return <main className="portal"><header className="topbar"><a className="brand" href="/">núcleo<span className="brand-dot">.</span></a><a href="/conta" className="panel-secondary">Minha conta</a></header><div className="intake-container"><div className="panel-top"><div><span className="panel-breadcrumb">Administração Núcleo</span><h1>Confiança e exceções</h1></div></div><ReviewUI credentials={data.credentials} flags={data.flags}/></div></main>;
}
