"use client";
import {NucleoIcon} from "../../../../packages/ui/icons";


import { useEffect, useRef, useState, type ReactNode } from "react";
import { searchDemo, type Purpose } from "../lib/demo-search";
import { PropertyCard } from "./property-card";
import {parseSearchIntent} from "../lib/search-intent";
import {requestFlowSearch} from "../lib/flow-search-client";
import {PublicSearchFilters} from "./public-search-filters";
import {exploreHref,readExploreFilters,type ExploreFilters} from "../lib/explore-filters";
import {FavoritesPanel} from "./favorites";
import {CreditMenu} from "./components/credit-menu";
import {CatalogCard} from "./catalog-card";
import {type CatalogResult,type CatalogRegion,catalogHref} from "../lib/catalog";

type Recognition = {
  lang: string;
  interimResults: boolean;
  onresult: ((event: { results: ArrayLike<ArrayLike<{transcript:string}>> })=>void)|null;
  onerror: (()=>void)|null;
  onend: (()=>void)|null;
  start():void;
  stop():void;
};
type RecognitionCtor = new () => Recognition;

const examples = [
  "Apartamento no Água Verde até 900 mil",
  "Casa em Santa Felicidade com piscina",
  "3 quartos e 2 vagas",
];

export function Portal({catalog,regions=[],creditBanner}:{catalog?:CatalogResult|null;regions?:CatalogRegion[];creditBanner?:ReactNode}) {
  const live=catalog!==undefined;
  const [theme,setTheme] = useState<"dark"|"light">("light");
  const [purpose,setPurpose] = useState<Purpose>("sale");
  const [query,setQuery] = useState("");
  const [filterDraft,setFilterDraft]=useState(()=>readExploreFilters({}));
  function field<K extends keyof ExploreFilters>(k:K,v:ExploreFilters[K]){setFilterDraft(f=>({...f,[k]:v}));}
  const [submitted,setSubmitted] = useState("");
  const [searched,setSearched] = useState(false);
  const [listening,setListening] = useState(false);
  const [searchPending,setSearchPending]=useState(false);
  const searchLock=useRef(false);
  const [notice,setNotice] = useState("");
  const recognitionRef = useRef<Recognition|null>(null);
  const resultsRef = useRef<HTMLElement|null>(null);
  const result=searchDemo(submitted,purpose);
  useEffect(()=>{
    const stored=localStorage.getItem("nucleo-portal-theme");
    if(stored==="light"||stored==="dark") setTheme(stored);
    return ()=>{recognitionRef.current?.stop();};
  },[]);
  function changeTheme(){
    const value=theme==="dark"?"light":"dark";
    setTheme(value);
    localStorage.setItem("nucleo-portal-theme",value);
  }
  async function submit(value=query){
    if(live){if(searchLock.current)return;searchLock.current=true;setSearchPending(true);const spoken=parseSearchIntent(value).purpose, text=value.trim().slice(0,400);
      const token=await requestFlowSearch(text);
      window.location.assign(exploreHref({...filterDraft,purpose:spoken==="all"?purpose:spoken,query:text},1,token));return;}
    setSubmitted(value);
    setSearched(true);
    setNotice("");
    requestAnimationFrame(()=>resultsRef.current?.scrollIntoView({behavior:window.matchMedia("(prefers-reduced-motion: reduce)").matches?"instant":"smooth",block:"start"}));
  }
  function voice(){
    if(listening){recognitionRef.current?.stop();setListening(false);return;}
    const browser=window as typeof window & {SpeechRecognition?:RecognitionCtor;webkitSpeechRecognition?:RecognitionCtor};
    const Constructor=browser.SpeechRecognition??browser.webkitSpeechRecognition;
    if(!Constructor){setNotice("A pesquisa por voz não está disponível neste navegador. Você pode digitar normalmente.");return;}
    const recognition=new Constructor();
    recognitionRef.current=recognition;
    recognition.lang="pt-BR";
    recognition.interimResults=false;
    recognition.onresult=event=>{const spoken=event.results[0]?.[0]?.transcript??"";setQuery(spoken);setNotice("Revise a transcrição e selecione Buscar.");};
    recognition.onerror=()=>{setNotice("Não foi possível captar a voz. Use o campo de texto.");setListening(false);};
    recognition.onend=()=>setListening(false);
    try { recognition.start();setListening(true);setNotice("O reconhecimento de voz do navegador está ativo."); }
    catch {setNotice("Não foi possível iniciar o microfone.");setListening(false);}
  }
  return <main className="portal public-portal portal-home" data-theme={theme}>
    <header className="topbar portal-centered-header">
      <nav aria-label="Comprar, alugar e crédito" className="navigation portal-nav-left">
        <button aria-pressed={purpose==="sale"} onClick={()=>{setPurpose("sale");setSearched(false);setSubmitted("");}}>Comprar</button>
        <button aria-pressed={purpose==="rent"} onClick={()=>{setPurpose("rent");setSearched(false);setSubmitted("");}}>Alugar</button>
        {live&&<CreditMenu/>}
      </nav>
      <a className="brand" href="/" aria-label="Núcleo, início">núcleo<span className="brand-dot">.</span></a>
      <div className="portal-nav-end"><nav aria-label="Serviços e exploração" className="navigation portal-nav-right">
        {live&&<a className="valuation-nav-link" href="/avaliar">Avaliar meu imóvel</a>}{live&&<a href="/profissionais">Encontrar profissionais</a>}
        <a href={live?"/explorar":"/demonstracao/explorar"} target="_blank" rel="noopener noreferrer">Explorar <NucleoIcon className="nav-external" name="external" size={13}/><span className="sr-only"> (abre em nova aba)</span></a>
      </nav>
      <div className="header-actions">{live&&<FavoritesPanel/>}<a className="header-login" href="/conta">Minha conta</a>{!live&&<span className="demo-label"><i/> Ambiente de teste</span>}<button className="theme-button" onClick={changeTheme} aria-label={theme==="dark"?"Ativar tema claro":"Ativar tema escuro"}><NucleoIcon name={theme==="dark"?"sun":"moon"} size={20}/></button></div></div>
    </header>
    <section className={live?"hero hero-photographic":"hero"} aria-labelledby="hero-title">
      {!live&&<div className="orbital" aria-hidden="true"><div/><div/><div/><div/><span/></div>}
      <div className="hero-inner">
        {!live&&<div className="eyebrow"><span/> Uma nova forma de encontrar imóveis</div>}
        <h1 id="hero-title">Seu próximo imóvel<br/> começa com <em>uma conversa.</em></h1>
        <p className="hero-description">Conte como você gostaria de morar. Encontre as opções que fazem sentido para a sua rotina.</p>
        <form className={"search-panel"+(live?" home-search-panel":"")} onSubmit={e=>{e.preventDefault();submit();}}>
          <div className="search-tabs" aria-label="Tipo de negócio"><button type="button" aria-pressed={purpose==="sale"} onClick={()=>setPurpose("sale")}>Comprar</button><button type="button" aria-pressed={purpose==="rent"} onClick={()=>setPurpose("rent")}>Alugar</button></div>
          <div className="hero-query-row"><label className="sr-only" htmlFor="property-query">Descreva seu imóvel</label>
          <textarea id="property-query" rows={2} maxLength={400} value={query} onChange={e=>setQuery(e.target.value)} placeholder="Quero um apartamento no Água Verde, com 3 quartos e até R$ 900 mil..." />
          <div className="search-footer">{live?<span aria-hidden="true"/>:<span className="location-tag"><NucleoIcon name="pin" size={17}/> Curitiba, PR</span>}<div className="search-actions"><button type="button" className={"microphone"+(listening?" listening":"")} onClick={voice} aria-label={listening?"Parar reconhecimento de voz":"Pesquisar por voz"} aria-pressed={listening}><NucleoIcon name={listening?"square":"mic"} size={21}/><span>{listening?"Parar":"Voz"}</span></button><button className="search-button" type="submit" disabled={searchPending}>{searchPending?"Buscando…":"Buscar"} <NucleoIcon name="external" size={17}/></button></div></div></div>
          {notice&&<p className="inline-notice" role="status">{notice}</p>}
          {live&&<PublicSearchFilters draft={filterDraft} regions={regions} field={field}/>}
        </form>
        <div className="suggestions"><span>Experimente</span>{examples.map(example=><button key={example} disabled={searchPending} onClick={()=>{setQuery(example);submit(example);}}>{example}</button>)}</div>
      </div>
    </section>
    {live&&<section className="home-valuation"><div className="home-valuation-symbol" aria-hidden="true"><NucleoIcon name="valuation" size={48}/></div><div><h2>Quanto vale o seu imóvel?</h2><p>Descubra uma referência de preço gratuitamente e receba atendimento imobiliário.</p></div><a href="/avaliar" className="panel-primary">Avaliar meu imóvel <NucleoIcon name="external" size={17}/></a></section>}
    {live?<section className="results" id="resultados"><div className="results-heading"><div><p className="section-kicker">IMÓVEIS</p><h2>Explore as possibilidades</h2></div><a className="panel-secondary" href={catalogHref({purpose})}>Ver todos</a></div>
      {catalog===null?<div className="empty"><h3>Catálogo temporariamente indisponível</h3><p>Tente novamente em instantes.</p></div>:catalog.items.filter(p=>p.purpose===purpose).length?<div className="property-grid">{catalog.items.filter(p=>p.purpose===purpose).map(p=><CatalogCard key={p.id+p.purpose} property={p}/>)}</div>:<div className="empty"><h3>Nenhum imóvel disponível</h3><p>Confira outras opções no catálogo.</p><a className="panel-secondary" href={catalogHref({purpose})}>Explorar catálogo</a></div>}
      </section>:<section ref={resultsRef} className="results" id="resultados" aria-labelledby="results-title">
      <div className="results-heading"><div><p className="section-kicker">CURITIBA · DEMONSTRAÇÃO</p><h2 id="results-title">{searched?"Resultados da pesquisa":"Explore as possibilidades"}</h2></div><p role="status" className="result-count">{result.properties.length} imóveis fictícios</p></div>
      {searched&&result.filters.length>0&&<div className="filter-summary">{result.filters.map(f=><span key={f}>{f}</span>)}<button onClick={()=>{setSubmitted("");setQuery("");setSearched(false);}}>Limpar</button></div>}
      {searched&&result.filters.length===0&&submitted.trim()&&<p className="search-explanation">A demonstração local ainda não interpreta todos os critérios. Os imóveis abaixo correspondem à modalidade selecionada.</p>}
      {result.properties.length===0?<div className="empty"><h3>Nenhum imóvel nesta demonstração</h3><p>Experimente reduzir os critérios ou selecionar outra modalidade.</p><button onClick={()=>{setSubmitted("");setQuery("");setSearched(false);}}>Limpar pesquisa</button></div>:<div className="property-grid">{result.properties.map(property=><PropertyCard key={property.id} property={property}/>)}</div>}
      <p className="prototype-note">Os imóveis desta demonstração são ilustrativos e não estão disponíveis para negociação.</p>
    </section>}
    {live&&creditBanner}
    {live&&<section className="seo-related seo-home-links"><h2>Imóveis em Curitiba</h2><nav aria-label="Encontre imóveis por finalidade"><a href="/avaliacao-de-imovel/curitiba">Avaliação de imóveis em Curitiba</a>{catalog?.items.some(p=>p.city==="Curitiba"&&p.uf==="PR"&&p.purpose==="sale")&&<a href="/comprar/curitiba">Imóveis à venda em Curitiba</a>}{catalog?.items.some(p=>p.city==="Curitiba"&&p.uf==="PR"&&p.purpose==="rent")&&<a href="/alugar/curitiba">Imóveis para alugar em Curitiba</a>}</nav></section>}
    <footer className="site-footer"><span>núcleo.</span><span>{live?"© 2026 Núcleo":"© 2026 Núcleo · Demonstração"}</span></footer>
  </main>;
}
