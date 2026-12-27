import type {Metadata} from "next";
import {canonical,noIndex,publicPageRobots} from "../../../lib/seo";
import {notFound} from "next/navigation";
import {authClient} from "../../../lib/auth/server";
import {isUuid} from "../../../lib/panel";
import {publicDirectoryPortfolio,publicDirectoryLogos} from "../../../lib/catalog-server";
import {directoryPage} from "../../../lib/directory";
import {scoreLabel,type PublicReputation} from "../../../lib/reputation";
import {CatalogCard} from "../../catalog-card";
import {DirectoryAvatar} from "../directory-avatar";
import {DirectoryHeader} from "../directory-header";
import {DirectoryContact} from "../contact-form";
export const dynamic="force-dynamic";
export async function generateMetadata({params,searchParams}:{params:Promise<{org:string}>;searchParams:Promise<{page?:string}>}):Promise<Metadata>{const {org}=await params;if(!isUuid(org))return {title:"Profissional | Núcleo",robots:noIndex};const c=await authClient();const r=await c?.rpc("nucleo_reputation_public",{p_org:org,p_member:null,p_page:1});if(!r?.data||r.error)return {title:"Profissional | Núcleo",robots:noIndex};const d=r.data as PublicReputation;return {title:d.name+" | Núcleo",description:"Conheça os imóveis e avaliações de "+d.name+".",robots:publicPageRobots(directoryPage((await searchParams).page)===1),alternates:{canonical:canonical("/profissionais/"+org)}};}
export default async function Page({params,searchParams}:{params:Promise<{org:string}>;searchParams:Promise<{page?:string}>}){
 const {org}=await params;if(!isUuid(org))notFound();const page=directoryPage((await searchParams).page),c=await authClient();if(!c)notFound();
 const [rep,portfolio,user,logos]=await Promise.all([c.rpc("nucleo_reputation_public",{p_org:org,p_member:null,p_page:1}),publicDirectoryPortfolio(org,page),c.auth.getUser(),publicDirectoryLogos([org])]);
 if(rep.error||!rep.data)notFound();const d=rep.data as PublicReputation,loggedIn=!!user.data.user?.email_confirmed_at,registered=loggedIn&&!!(await c.rpc("nucleo_my_registration")).data;
 return <main className="portal public-portal directory-page"><DirectoryHeader/><div className="directory-shell"><nav className="detail-breadcrumb"><a href="/">Início</a><span>/</span><a href="/profissionais">Profissionais</a><span>/</span><span>{d.name}</span></nav>
 <div className="directory-profile"><DirectoryAvatar name={d.name} logoId={logos[org]} large/><div><p>{d.kind==="company"?"Imobiliária verificada":"Corretor autônomo verificado"}</p><h1>{d.name}</h1><strong className="directory-score">{d.count?"★ "+scoreLabel(d.average)+" · "+d.count+" avaliações":"Sem avaliações"}</strong></div><a className="panel-primary" href="#contato">Solicitar atendimento</a></div>
 <div className="directory-profile-grid"><div><section className="directory-portfolio"><div className="directory-results-head"><h2>Imóveis disponíveis <span>{portfolio?.total??"—"}</span></h2></div>{!portfolio?<p>Não foi possível carregar a carteira.</p>:portfolio.items.length?<div className="property-grid">{portfolio.items.map(p=><CatalogCard key={p.id+p.purpose} property={p} exploration advertiser={org}/>)}</div>:<div className="empty">Nenhum imóvel publicado no momento.</div>}{portfolio&&portfolio.total>24&&<nav className="catalog-pagination">{page>1&&<a className="panel-secondary" href={"?page="+(page-1)}>Anterior</a>}<span>{page} de {Math.ceil(portfolio.total/24)}</span>{page*24<portfolio.total&&<a className="panel-secondary" href={"?page="+(page+1)}>Próxima</a>}</nav>}</section>
 <section className="detail-info directory-review-summary"><div className="directory-results-head"><h2>Avaliações</h2><a className="panel-secondary" href={"/reputacao/"+org}>Ver todas</a></div>{d.reviews.length?d.reviews.slice(0,3).map(r=><article className="reputation-entry" key={r.id}><strong className="directory-score" aria-label={r.rating+" de 5 estrelas"}>{"★".repeat(r.rating)}{"☆".repeat(5-r.rating)}</strong><p>{r.comment||"Avaliação sem comentário."}</p>{r.response&&<div className="reputation-response"><strong>Resposta</strong><p>{r.response}</p></div>}</article>):<p>Este profissional ainda não possui avaliações publicadas.</p>}</section></div><DirectoryContact org={org} name={d.name} registered={registered} loggedIn={loggedIn}/></div></div><footer className="site-footer"><span>núcleo.</span><span>© 2026 Núcleo</span></footer></main>
}
