import {redirect} from "next/navigation";
import {authClient} from "../../lib/auth/server";
import {type Org,type Snapshot,isUuid} from "../../lib/panel";
import {PanelUI} from "./panel-ui";
import {AuthShell} from "../auth/auth-shell";
export const dynamic="force-dynamic";
export default async function Page({searchParams}:{searchParams:Promise<{org?:string;tab?:string}>}){
 const client=await authClient();
 if(!client)redirect("/entrar");
 const {data:{user},error}=await client.auth.getUser();
 if(error||!user||!user.email_confirmed_at)redirect("/entrar");
 const organizations=await client.rpc("nucleo_my_organizations");
 if(organizations.error)return <AuthShell title="Espaço profissional" description="Não foi possível carregar as organizações."><p>Confira se as migrações locais foram aplicadas.</p><a href="/conta">Voltar para minha conta</a></AuthShell>;
 const orgs=organizations.data as Org[];
 const query=await searchParams;
 if(!orgs.length)return <AuthShell title="Espaço profissional" description="Nenhuma organização ativa ou pendente associada à sua conta."><a href="/conta">Voltar para minha conta</a></AuthShell>;
 const selected=query.org===undefined?orgs[0]:isUuid(query.org)?orgs.find(o=>o.id===query.org):null;
 if(!selected)return <AuthShell title="Organização indisponível" description="Selecione uma organização à qual você pertence."><a href="/painel">Voltar ao painel</a></AuthShell>;
 const result=await client.rpc("nucleo_panel_snapshot",{p_org:selected.id});
 if(result.error||!result.data)return <AuthShell title="Espaço profissional" description="Não foi possível carregar o painel."><a href="/conta">Voltar para minha conta</a></AuthShell>;
 return <PanelUI key={selected.id} data={result.data as Snapshot} organizations={orgs} initialTab={query.tab==="inventory"?"inventory":"overview"}/>;
}
