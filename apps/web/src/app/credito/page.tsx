import type {Metadata} from "next";
import {NucleoIcon} from "../../../../../packages/ui/icons";
import {CreditMenu} from "../components/credit-menu";
import {CreditBanner} from "../components/credit-banner";
import {canonical,noIndex} from "../../lib/seo";

export const metadata:Metadata={title:"Crédito imobiliário | Núcleo",description:"Conheça financiamento imobiliário e crédito com garantia de imóvel.",robots:noIndex,alternates:{canonical:canonical("/credito")}};

export default function CreditPage(){
 return <main className="portal public-portal credit-page">
  <header className="topbar"><a className="brand" href="/" aria-label="Núcleo, início">núcleo<span className="brand-dot">.</span></a><nav className="navigation" aria-label="Navegação principal"><a href="/">Buscar imóveis</a><a href="/avaliar">Avaliar meu imóvel</a><CreditMenu/><a href="/profissionais">Encontrar profissionais</a><a href="/explorar">Explorar</a></nav><a className="header-login" href="/conta">Minha conta</a></header>
  <CreditBanner detail/>
  <section className="credit-products" aria-label="Modalidades de crédito">
   <article className="credit-product" id="financiamento">
    <NucleoIcon name="inventory" size={34}/>
    <h2>Financiamento imobiliário</h2>
    <p>Crédito destinado à compra de um imóvel. Parte do preço pode ser paga com recursos próprios e o restante financiado, conforme análise e condições da instituição financeira.</p>
    <a className="panel-secondary" href="/credito/financiamento">Consultar financiamento <NucleoIcon name="arrow" size={17}/></a>
   </article>
   <article className="credit-product" id="garantia">
    <NucleoIcon name="finance" size={34}/>
    <h2>Crédito com garantia de imóvel</h2>
    <p>Também conhecido como Home Equity, é uma modalidade em que um imóvel é oferecido como garantia de uma operação de crédito. As condições dependem da análise da instituição financeira e o imóvel pode ser perdido em caso de inadimplência.</p>
    <a className="panel-secondary" href="/credito/garantia">Conhecer Home Equity <NucleoIcon name="arrow" size={17}/></a>
   </article>
  </section>
  <footer className="site-footer"><span>núcleo.</span><span>© 2026 Núcleo</span></footer>
 </main>;
}
