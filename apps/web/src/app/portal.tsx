"use client";

import { useEffect, useRef, useState } from "react";
import { searchDemo, type Purpose } from "../lib/demo-search";
import { PropertyCard } from "./property-card";
import {CatalogCard} from "./catalog-card";
import {type CatalogResult,catalogHref} from "../lib/catalog";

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

export function Portal({catalog}:{catalog?:CatalogResult|null}) {
  const live=catalog!==undefined;
  const [theme,setTheme] = useState<"dark"|"light">("dark");
  const [purpose,setPurpose] = useState<Purpose>("sale");
  const [query,setQuery] = useState("");
  const [submitted,setSubmitted] = useState("");
  const [searched,setSearched] = useState(false);
  const [listening,setListening] = useState(false);
  const [notice,setNotice] = useState("");
  const recognitionRef = useRef<Recognition|null>(null);
  const resultsRef = useRef<HTMLElement|null>(null);
  const result=searchDemo(submitted,purpose);
  useEffect(()=>{
    const stored=localStorage.getItem("nucleo-theme");
    if(stored==="light"||stored==="dark") setTheme(stored);
    return ()=>{recognitionRef.current?.stop();};
  },[]);
  function changeTheme(){
    const value=theme==="dark"?"light":"dark";
    setTheme(value);
    localStorage.setItem("nucleo-theme",value);
  }
  function submit(value=query){
    if(live){location.assign(catalogHref({purpose,query:value}));return;}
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
  return <main className="portal" data-theme={theme}>
    <header className="topbar">
      <a className="brand" href="/" aria-label="Núcleo, início"><span className="brand-mark" aria-hidden="true"><i/><i/><i/></span>núcleo<span className="brand-dot">.</span></a>
      <nav aria-label="Navegação principal" className="navigation">
        <button aria-pressed={purpose==="sale"} onClick={()=>{setPurpose("sale");setSearched(false);setSubmitted("");}}>Comprar</button>
        <button aria-pressed={purpose==="rent"} onClick={()=>{setPurpose("rent");setSearched(false);setSubmitted("");}}>Alugar</button>
        <a href={live?"/explorar":"/demonstracao/explorar"} target="_blank" rel="noopener noreferrer">Explorar <span className="nav-external" aria-hidden="true">↗</span><span className="sr-only"> (abre em nova aba)</span></a>
      </nav>
      <div className="header-actions"><a className="header-login" href="/conta">Minha conta</a><span className="demo-label"><i/> Ambiente de teste</span><button className="theme-button" onClick={changeTheme} aria-label={theme==="dark"?"Ativar tema claro":"Ativar tema escuro"}>{theme==="dark"?"☀":"☾"}</button></div>
    </header>
    <section className="hero" aria-labelledby="hero-title">
      <div className="orbital" aria-hidden="true"><div/><div/><div/><div/><span/></div>
      <div className="hero-inner">
        <div className="eyebrow"><span/> Uma nova forma de encontrar imóveis</div>
        <h1 id="hero-title">Seu próximo imóvel<br/> começa com <em>uma conversa.</em></h1>
        <p className="hero-description">Conte como você gostaria de morar. Encontre as opções que fazem sentido para a sua rotina.</p>
        <form className="search-panel" onSubmit={e=>{e.preventDefault();submit();}}>
          <div className="search-tabs" aria-label="Tipo de negócio"><button type="button" aria-pressed={purpose==="sale"} onClick={()=>setPurpose("sale")}>Comprar</button><button type="button" aria-pressed={purpose==="rent"} onClick={()=>setPurpose("rent")}>Alugar</button></div>
          <label className="sr-only" htmlFor="property-query">Descreva seu imóvel</label>
          <textarea id="property-query" rows={2} value={query} onChange={e=>setQuery(e.target.value)} placeholder="Quero um apartamento no Água Verde, com 3 quartos e até R$ 900 mil..." />
          <div className="search-footer"><span className="location-tag"><span aria-hidden="true">⌖</span> Curitiba, PR</span><div className="search-actions"><button type="button" className={"microphone"+(listening?" listening":"")} onClick={voice} aria-label={listening?"Parar reconhecimento de voz":"Pesquisar por voz"} aria-pressed={listening}><span aria-hidden="true">◉</span><span>{listening?"Parar":"Voz"}</span></button><button className="search-button" type="submit">Buscar <span aria-hidden="true">↗</span></button></div></div>
          {notice&&<p className="inline-notice" role="status">{notice}</p>}
        </form>
        <div className="suggestions"><span>Experimente</span>{examples.map(example=><button key={example} onClick={()=>{setQuery(example);submit(example);}}>{example}</button>)}</div>
      </div>
    </section>
    {live?<section className="results" id="resultados"><div className="results-heading"><div><p className="section-kicker">CATÁLOGO LOCAL</p><h2>Explore as possibilidades</h2></div><a className="panel-secondary" href={catalogHref({purpose})}>Ver todos</a></div>
      {catalog===null?<div className="empty"><h3>Catálogo em configuração</h3><p>Confira a conexão com o banco de dados local.</p></div>:catalog.items.filter(p=>p.purpose===purpose).length?<div className="property-grid">{catalog.items.filter(p=>p.purpose===purpose).map(p=><CatalogCard key={p.id+p.purpose} property={p}/>)}</div>:<div className="empty"><h3>Nenhum imóvel liberado nesta prévia</h3><p>Os anúncios liberados no Pro aparecerão aqui automaticamente.</p><a className="panel-secondary" href={catalogHref({purpose})}>Explorar catálogo</a></div>}
      <p className="prototype-note">Catálogo local com dados liberados; pesquisa por regras. <a className="panel-detail-link" href="/demonstracao">Ver demonstração fictícia</a></p></section>:<section ref={resultsRef} className="results" id="resultados" aria-labelledby="results-title">
      <div className="results-heading"><div><p className="section-kicker">CURITIBA · DEMONSTRAÇÃO</p><h2 id="results-title">{searched?"Resultados da pesquisa":"Explore as possibilidades"}</h2></div><p role="status" className="result-count">{result.properties.length} imóveis fictícios</p></div>
      {searched&&result.filters.length>0&&<div className="filter-summary">{result.filters.map(f=><span key={f}>{f}</span>)}<button onClick={()=>{setSubmitted("");setQuery("");setSearched(false);}}>Limpar</button></div>}
      {searched&&result.filters.length===0&&submitted.trim()&&<p className="search-explanation">A demonstração local ainda não interpreta todos os critérios. Os imóveis abaixo correspondem à modalidade selecionada.</p>}
      {result.properties.length===0?<div className="empty"><h3>Nenhum imóvel nesta demonstração</h3><p>Experimente reduzir os critérios ou selecionar outra modalidade.</p><button onClick={()=>{setSubmitted("");setQuery("");setSearched(false);}}>Limpar pesquisa</button></div>:<div className="property-grid">{result.properties.map(property=><PropertyCard key={property.id} property={property}/>)}</div>}
      <p className="prototype-note">Pesquisa demonstrativa por regras locais, sem inteligência artificial conectada ou anúncios de terceiros. Fotos reais autorizadas serão integradas ao portal posteriormente.</p>
    </section>}
    <footer className="site-footer"><span>núcleo.</span><span>© 2026 · Protótipo local</span></footer>
  </main>;
}
