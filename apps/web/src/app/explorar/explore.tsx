"use client";

import { useEffect, useState } from "react";
import { allRegions, exploreDemo, type ExplorePurpose } from "../../lib/demo-search";
import { PropertyCard } from "../property-card";

const options = [{value:"all",label:"Todos"},{value:"sale",label:"Comprar"},{value:"rent",label:"Alugar"}] as const;

export function Explore() {
  const [theme,setTheme]=useState<"dark"|"light">("dark");
  const [purpose,setPurpose]=useState<ExplorePurpose>("all");
  const [region,setRegion]=useState("all");
  const { featured, regular, count }=exploreDemo(purpose,region);
  useEffect(()=>{
    const stored=localStorage.getItem("nucleo-theme");
    if(stored==="dark"||stored==="light")setTheme(stored);
  },[]);
  function changeTheme(){
    const next=theme==="dark"?"light":"dark";
    setTheme(next);
    localStorage.setItem("nucleo-theme",next);
  }
  return <main className="portal explore-page" data-theme={theme}>
    <header className="topbar">
      <a className="brand" href="/" aria-label="Núcleo, início"><span className="brand-mark" aria-hidden="true"><i/><i/><i/></span>núcleo<span className="brand-dot">.</span></a>
      <nav className="navigation" aria-label="Navegação principal"><a href="/">Busca inteligente</a><a href="/explorar" aria-current="page">Explorar</a></nav>
      <div className="header-actions"><a className="header-login" href="/conta">Minha conta</a><span className="demo-label"><i/> Ambiente de teste</span><button className="theme-button" onClick={changeTheme} aria-label={theme==="dark"?"Ativar tema claro":"Ativar tema escuro"}>{theme==="dark"?"☀":"☾"}</button></div>
    </header>
    <section className="explore-intro" aria-labelledby="explore-title">
      <div className="explore-intro-copy">
        <p className="section-kicker">CURITIBA, PARANÁ</p>
        <h1 id="explore-title">Descubra os imóveis da cidade.</h1>
        <p>Explore opções de compra e locação, com destaques por região.</p>
      </div>
      <div className="purpose-switch" aria-label="Tipo de negociação">
        {options.map(option=><button type="button" key={option.value} aria-pressed={purpose===option.value} onClick={()=>setPurpose(option.value)}>{option.label}</button>)}
      </div>
    </section>
    <section className="explore-section featured-section" aria-labelledby="featured-title">
      <div className="explore-section-heading">
        <div><h2 id="featured-title">Imóveis em destaque</h2><p className="explore-subtitle">Selecione uma região para ver seus destaques.</p></div>
        <div className="region-filter"><label htmlFor="featured-region">Região dos destaques</label><select id="featured-region" value={region} onChange={event=>setRegion(event.target.value)}><option value="all">Todas as regiões</option>{allRegions.map(name=><option key={name} value={name}>{name}</option>)}</select></div>
      </div>
      <p className="section-result-count" role="status">{featured.length} {featured.length===1?"destaque":"destaques"} de demonstração{region!=="all"?" em "+region:""}</p>
      {featured.length?<div className="property-grid featured-grid">{featured.map(property=><PropertyCard key={property.id} property={property} featured/>)}</div>:<div className="empty"><h3>Sem imóveis em destaque nesta região</h3><p>Escolha outra região ou explore os demais imóveis abaixo.</p><button onClick={()=>setRegion("all")}>Ver todas as regiões</button></div>}
    </section>
    <section className="explore-section regular-section" aria-labelledby="regular-title">
      <div className="explore-section-heading"><div><h2 id="regular-title">Mais imóveis</h2><p className="explore-subtitle">Outras opções disponíveis no catálogo demonstrativo.</p></div><span className="result-count" role="status">{regular.length} de {count} imóveis fictícios</span></div>
      {regular.length?<div className="property-grid">{regular.map(property=><PropertyCard key={property.id} property={property}/>)}</div>:<div className="empty"><h3>Todos os imóveis desta seleção estão nos destaques.</h3><button onClick={()=>{setPurpose("all");setRegion("all");}}>Ver catálogo completo</button></div>}
      <p className="prototype-note">Os anúncios e destaques desta página são fictícios. As imagens reais, a classificação de destaques e o catálogo em tempo real serão integrados posteriormente.</p>
    </section>
    <footer className="site-footer"><span>núcleo.</span><span>© 2026 · Protótipo local</span></footer>
  </main>;
}
