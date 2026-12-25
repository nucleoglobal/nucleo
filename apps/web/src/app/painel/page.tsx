import {redirect} from "next/navigation";
import {authClient} from "../../lib/auth/server";
import {type Org,type Snapshot,type PortfolioResult,type PortfolioFilters,isUuid,parseBRL,categoryLabels,availabilityLabels} from "../../lib/panel";
import {isCredentialState,professionalStatus} from "../../lib/verification";
import {PanelUI} from "./panel-ui";
import {AuthShell} from "../auth/auth-shell";
export const dynamic="force-dynamic";
export default async function Page({searchParams}:{searchParams:Promise<{org?:string;tab?:string;q?:string;purpose?:string;category?:string;availability?:string;member?:string;min?:string;max?:string;page?:string}>}){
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
 const [result,verification]=await Promise.all([client.rpc("nucleo_panel_snapshot",{p_org:selected.id}),client.rpc("nucleo_verification_status",{p_org:selected.id})]);
 const status=professionalStatus(!verification.error&&isCredentialState(verification.data?.state)?verification.data.state:null,selected);
 if(result.error||!result.data)return <AuthShell title="Espaço profissional" description="Não foi possível carregar o painel."><a href="/conta">Voltar para minha conta</a></AuthShell>;
 const filters:PortfolioFilters={q:(query.q??"").slice(0,200),purpose:["sale","rent"].includes(query.purpose??"")?query.purpose!:"",category:Object.hasOwn(categoryLabels,query.category??"")?query.category!:"",availability:Object.hasOwn(availabilityLabels,query.availability??"")?query.availability!:"",member:isUuid(query.member)?query.member:"",min:(query.min??"").slice(0,30),max:(query.max??"").slice(0,30),page:/^\d{1,6}$/.test(query.page??"")?Math.max(1,Number(query.page)):1};
 const min=filters.min?parseBRL(filters.min):null,max=filters.max?parseBRL(filters.max):null;
 const filterError=!!((filters.min&&min===null)||(filters.max&&max===null)||(min!==null&&max!==null&&min>max));
 let portfolio:PortfolioResult|null=null;
 if(query.tab==="inventory"&&!filterError){
  const list=await client.rpc("nucleo_portfolio_search",{p_org:selected.id,p_query:filters.q,p_purpose:filters.purpose||null,p_category:filters.category||null,p_availability:filters.availability||null,p_member:filters.member||null,p_min:min,p_max:max,p_page:filters.page});
  if(!list.error)portfolio=list.data as PortfolioResult;
 }
 return <PanelUI key={selected.id} data={result.data as Snapshot} organizations={orgs} initialTab={query.tab==="inventory"?"inventory":"overview"} professionalStatus={status} portfolio={portfolio} filters={filters} filterError={filterError}/>;
}
