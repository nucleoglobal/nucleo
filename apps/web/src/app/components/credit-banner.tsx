import {NucleoIcon} from "../../../../../packages/ui/icons";
export function CreditBanner({detail=false}:{detail?:boolean}){
 return <section className="home-credit" aria-labelledby="home-credit-title">
  <div className="home-credit-inner home-credit-explainer">
   <div className="home-credit-copy">
    <p className="home-credit-kicker">Crédito imobiliário</p>
    {detail?<h1 id="home-credit-title">Crédito para <em>novas possibilidades.</em></h1>:<h2 id="home-credit-title">Seu imóvel pode abrir <em>novas possibilidades.</em></h2>}
    <p>Encontre opções de crédito para comprar um imóvel ou utilizar seu patrimônio como garantia para seus projetos.</p>
    {!detail&&<a href="/credito" className="panel-primary">Conhecer opções de crédito <NucleoIcon name="arrow" size={19}/></a>}
   </div>
   <div className="home-credit-media credit-explainer-media"><img src="/credit/home-equity-lifestyle.webp" alt="Casal conversando e sorrindo em casa" width={1536} height={1024} loading="lazy" decoding="async"/></div>
  </div>
 </section>;
}
