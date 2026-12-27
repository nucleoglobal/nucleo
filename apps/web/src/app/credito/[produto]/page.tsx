import {notFound} from "next/navigation";
import {authClient} from "../../../lib/auth/server";
import {CreditMenu} from "../../components/credit-menu";
import {CreditForm} from "../credit-form";
import {noIndex,canonical} from "../../../lib/seo";
export const dynamic="force-dynamic";
export async function generateMetadata({params}:{params:Promise<{produto:string}>}){const {produto}=await params;return {title:(produto==="garantia"?"Crédito com garantia de imóvel":"Financiamento imobiliário")+" | Núcleo",robots:noIndex,alternates:{canonical:canonical("/credito/"+produto)}};}
export default async function Page({params}:{params:Promise<{produto:string}>}){
 const {produto}=await params;if(produto!=="financiamento"&&produto!=="garantia")notFound();
 const equity=produto==="garantia",client=await authClient();
 const u=await client?.auth.getUser(),loggedIn=!!u?.data.user?.email_confirmed_at,registered=loggedIn&&!!(await client?.rpc("nucleo_my_registration"))?.data;
 return <main className="portal public-portal credit-page">
 <header className="topbar"><a className="brand" href="/">núcleo<span className="brand-dot">.</span></a><nav className="navigation"><a href="/">Buscar imóveis</a><a href="/credito">Crédito imobiliário</a><CreditMenu/><a href="/explorar">Explorar</a></nav><a className="header-login" href="/conta">Minha conta</a></header>
 <div className="credit-detail-layout"><section className="credit-detail-copy"><p className="home-credit-kicker">{equity?"Home Equity":"Financiamento imobiliário"}</p><h1>{equity?"Seu patrimônio. Novas possibilidades.":"Seu próximo imóvel começa com o crédito certo."}</h1>
 <p>{equity?"Utilize um imóvel como garantia para solicitar recursos para seus projetos, sem precisar vendê-lo. O crédito pode oferecer juros e prazos mais competitivos, conforme análise da instituição financeira, e ser utilizado para reformar, construir ou investir.":"Conheça as possibilidades de financiar a compra do seu imóvel. Informe o valor estimado e a entrada disponível para iniciar o atendimento."}</p>
 <img src={equity?"/credit/home-equity-lifestyle.webp":"/credit/architecture.webp"} alt={equity?"Casal conversando e sorrindo em casa":"Residência contemporânea"} width={1536} height={1024}/>
 </section><CreditForm kind={equity?"equity":"financing"} registered={registered} loggedIn={loggedIn}/></div>
 <section className="credit-steps"><h2>Como funciona</h2><div><article><h3>1. Envie seus dados</h3><p>Informe o imóvel e o valor pretendido.</p></article><article><h3>2. Converse com a equipe</h3><p>O Núcleo recebe sua solicitação para entender suas necessidades.</p></article><article><h3>3. Conheça as condições</h3><p>Uma eventual proposta dependerá da análise da instituição financeira.</p></article></div>
 <p className="credit-risk">Consulte o Custo Efetivo Total (CET), os encargos e todas as condições antes de contratar. {equity?"O imóvel dado em garantia pode ser perdido em caso de inadimplência.":""} O Núcleo não promete aprovação nem oferece taxas garantidas.</p></section>
 <footer className="site-footer"><span>núcleo.</span><span>© 2026 Núcleo</span></footer></main>;
}
