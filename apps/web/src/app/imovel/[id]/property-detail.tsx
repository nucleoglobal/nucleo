"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import type { DemoProperty } from "../../../lib/demo-search";
import { sortDemoOffers, type DemoOffer, type OfferSort } from "../../../lib/demo-offers";

const brl=new Intl.NumberFormat("pt-BR",{style:"currency",currency:"BRL",maximumFractionDigits:0});
const ratingFormat=new Intl.NumberFormat("pt-BR",{minimumFractionDigits:1,maximumFractionDigits:1});

export function PropertyDetail({property,offers}:{property:DemoProperty;offers:DemoOffer[]}) {
  const [theme,setTheme]=useState<"dark"|"light">("dark");
  const [sort,setSort]=useState<OfferSort>("reputation");
  const [saved,setSaved]=useState(false);
  const [message,setMessage]=useState("");
  const [selectedOffer,setSelectedOffer]=useState<string|null>(null);
  const sorted=sortDemoOffers(offers,sort);
  const minPrice=Math.min(...offers.map(offer=>offer.price));
  const storageKey=`nucleo-demo-favorite-${property.id}`;
  useEffect(()=>{
    const stored=localStorage.getItem("nucleo-theme");
    if(stored==="dark"||stored==="light")setTheme(stored);
    setSaved(localStorage.getItem(storageKey)==="1");
  },[storageKey]);
  function changeTheme(){
    const next=theme==="dark"?"light":"dark";
    setTheme(next);localStorage.setItem("nucleo-theme",next);
  }
  function save(){
    const next=!saved;
    setSaved(next);
    if(next)localStorage.setItem(storageKey,"1");
    else localStorage.removeItem(storageKey);
    setMessage(next?"Salvo neste navegador, como demonstração.":"Removido dos favoritos deste navegador.");
  }
  const selected=offers.find(offer=>offer.id===selectedOffer);
  return <main className="portal detail-page" data-theme={theme}>
    <header className="topbar">
      <Link className="brand" href="/" aria-label="Núcleo, início"><span className="brand-mark" aria-hidden="true"><i/><i/><i/></span>núcleo<span className="brand-dot">.</span></Link>
      <nav className="navigation" aria-label="Navegação principal"><Link href="/">Busca inteligente</Link><Link href="/explorar">Explorar</Link></nav>
      <div className="header-actions"><a className="header-login" href="/conta">Minha conta</a><span className="demo-label"><i/> Ambiente de teste</span><button className="theme-button" onClick={changeTheme} aria-label={theme==="dark"?"Ativar tema claro":"Ativar tema escuro"}>{theme==="dark"?"☀":"☾"}</button></div>
    </header>
    <div className="detail-container">
      <div className="detail-breadcrumb"><Link href="/explorar">← Explorar imóveis</Link><span aria-hidden="true">/</span><span>{property.neighborhood}</span></div>
      <section className="detail-heading" aria-labelledby="property-title"><div>
        <p className="section-kicker">{property.purpose==="sale"?"VENDA":"LOCAÇÃO"} · CURITIBA, PR</p>
        <h1 id="property-title">{property.category} · {property.neighborhood}</h1>
        <p>{property.bedrooms} quartos · {property.parking} vagas · {property.area} m²</p>
      </div><button className={"save-button"+(saved?" is-saved":"")} type="button" onClick={save} aria-pressed={saved}>{saved?"♥ Salvo":"♡ Salvar"}</button></section>
      {message&&<p className="detail-notice" role="status">{message}</p>}
      <div className="detail-grid">
        <section className="detail-main" aria-label="Informações do imóvel">
          <div className="detail-media">
            <span className="preview-tag">Imóvel fictício</span>
            <div className="detail-buildings" aria-hidden="true"><div/><div/><div/></div>
            <p>As fotografias autorizadas aparecerão aqui.</p>
          </div>
          <div className="detail-info"><h2>Sobre o imóvel</h2>
            <p>Exemplo de {property.category.toLowerCase()} na região de {property.neighborhood}, com {property.area} m² e {property.bedrooms} quartos. Esta é uma ficha demonstrativa, não um anúncio real.</p>
            <div className="detail-spec-grid">
              {[{label:"Área",value:`${property.area} m²`},{label:"Quartos",value:property.bedrooms},{label:"Vagas",value:property.parking}].map(item=><div key={item.label}><strong>{item.value}</strong><span>{item.label}</span></div>)}
            </div>
            <h2>Características informadas</h2>
            <div className="property-features">{property.features.map(feature=><span key={feature}>✓ {feature}</span>)}</div>
            <h2>Localização</h2>
            <p>{property.neighborhood}, Curitiba — PR. Endereço e mapa disponíveis após integração dos anúncios autorizados.</p>
          </div>
        </section>
        <aside className="detail-offers" aria-labelledby="offers-title">
          <div className="offer-summary">
            <p>{offers.length>1?"A partir de":"Valor apresentado"}</p>
            <h2>{brl.format(minPrice)}{property.purpose==="rent"&&<small> / mês</small>}</h2>
            <p>{offers.length} {offers.length===1?"anunciante fictício":"anunciantes fictícios"}</p>
            <div className="grouped-explanation"><span aria-hidden="true">◎</span> Um imóvel, diferentes ofertas comerciais.</div>
          </div>
          <div className="offers-heading">
            <h2 id="offers-title">Compare os anunciantes</h2>
            <label htmlFor="offer-sort">Ordenar por</label>
            <select id="offer-sort" value={sort} onChange={event=>setSort(event.target.value as OfferSort)}>
              <option value="reputation">Reputação</option><option value="price">Menor preço</option><option value="reviews">Número de avaliações</option>
            </select>
          </div>
          <div className="offer-list">{sorted.map(offer=><article key={offer.id} className="offer-card">
            <div className="offer-row"><span className={"agency-avatar "+offer.color}>{offer.initial}</span><div className="offer-agency"><h3>{offer.name}</h3><span className="offer-rating"><span aria-hidden="true">★</span> {ratingFormat.format(offer.rating)} <small>({offer.reviewCount} avaliações fictícias)</small></span><span className="offer-verification">Verificação simulada</span></div></div>
            <div className="offer-bottom"><strong>{brl.format(offer.price)}{property.purpose==="rent"&&<small> / mês</small>}</strong><button type="button" onClick={()=>{setSelectedOffer(offer.id);setMessage("");}}>Simular contato ↗</button></div>
          </article>)}</div>
          {selected&&<div className="demo-contact" role="status"><strong>Contato demonstrativo</strong><p>Você selecionou {selected.name}. Nenhuma mensagem foi enviada e nenhum dado pessoal foi solicitado.</p><button onClick={()=>setSelectedOffer(null)}>Fechar</button></div>}
          <p className="prototype-note">Notas, avaliações, anúncios e empresas desta página são inteiramente fictícios. A integração de reputação verificada e encaminhamento comercial ainda será implementada.</p>
        </aside>
      </div>
    </div>
    <footer className="site-footer"><span>núcleo.</span><span>© 2026 · Protótipo local</span></footer>
  </main>;
}
