"use client";
import {CreditMenu} from "../components/credit-menu";
import {NucleoIcon} from "../../../../../packages/ui/icons";

import {useEffect,useState,useRef} from "react";
import {type CatalogResult,type CatalogRegion} from "../../lib/catalog";
import {intentLabels,type SearchIntent} from "../../lib/search-intent";
import {exploreHref,type ExploreFilters} from "../../lib/explore-filters";
import {requestFlowSearch} from "../../lib/flow-search-client";
import {PublicSearchFilters} from "../public-search-filters";
import {FavoritesPanel} from "../favorites";
import {VoiceSearch} from "../demonstracao/sites/voice-search";
import {PropertyMapView} from "./property-map-view";
import {CatalogCard} from "../catalog-card";

function SearchIcon(){return <NucleoIcon name="search" size={21}/>;}
export function LiveExplore({result,regions,filters,page,intent,flowToken,mapStyleUrl,initialMap}:{result:CatalogResult|null;regions:CatalogRegion[];filters:ExploreFilters;page:number;intent:SearchIntent;flowToken?:string;mapStyleUrl:string|null;initialMap:boolean}){
 const [theme,setTheme]=useState<"dark"|"light">("light");
 const [view,setView]=useState<"list"|"map">(initialMap?"map":"list");
 const [draft,setDraft]=useState(filters);
 const [filtersOpen,setFiltersOpen]=useState(false);
 const [pending,setPending]=useState(false);const lock=useRef(false);
 async function search(){if(lock.current)return;lock.current=true;setPending(true);const token=draft.query.trim()===filters.query?flowToken:await requestFlowSearch(draft.query);const href=exploreHref(draft,1,token);window.location.assign(href+((href.includes("?")?"&":"?")+"view="+view));}
 useEffect(()=>{const t=localStorage.getItem("nucleo-portal-theme");if(t==="light"||t==="dark")setTheme(t);},[]);
 function changeView(next:"list"|"map"){const url=new URL(window.location.href);if(next==="map"&&page>1){url.searchParams.delete("page");url.searchParams.set("view","map");window.location.assign(url);return;}setView(next);if(next==="map")url.searchParams.set("view","map");else url.searchParams.set("view","list");window.history.replaceState(window.history.state,"",url);}
 function toggle(){const t=theme==="dark"?"light":"dark";setTheme(t);localStorage.setItem("nucleo-portal-theme",t);}
 function field<K extends keyof ExploreFilters>(k:K,v:ExploreFilters[K]){setDraft(f=>({...f,[k]:v}));}
 const total=result?.total??0,items=result?.items??[],last=Math.ceil(total/24);
 const recognized=intentLabels(intent);
 const hasFilters=!!(filters.query||filters.location||filters.category||filters.beds||filters.parking||filters.suites||filters.area||filters.maxPrice||filters.purpose!=="all");
 return <main className={"portal public-portal explore-page explore-v2"+(view==="map"?" explore-map-mode":"")+(filtersOpen?" explore-filters-open":"")} data-theme={theme}>
  <header className="topbar"><a className="brand" href="/" aria-label="Núcleo, início">núcleo<span className="brand-dot">.</span></a><nav className="navigation" aria-label="Navegação principal"><a href="/">Buscar</a><CreditMenu/><a href="/profissionais">Encontrar profissionais</a><a href="/explorar" aria-current="page">Explorar</a></nav><div className="header-actions"><FavoritesPanel intent={intent}/><a className="header-login" href="/conta">Minha conta</a><button className="theme-button" aria-label="Alternar tema" onClick={toggle}><NucleoIcon name={theme==="dark"?"sun":"moon"} size={20}/></button></div></header>
  <div className="explore-shell">
   <section className="explore-search-zone" aria-label="Pesquisa de imóveis">
    <div className="explore-page-title"><h1>Encontre seu próximo imóvel<span>.</span></h1><p>Explore por região, escolha seus filtros ou descreva o imóvel que procura.</p></div>
    {view==="map"&&<button className="explore-mobile-filter-toggle panel-secondary" type="button" aria-expanded={filtersOpen} aria-controls="explore-search-form" onClick={()=>setFiltersOpen(v=>!v)}><NucleoIcon name="filters" size={19}/>{filtersOpen?"Fechar filtros":"Pesquisar e filtrar"}</button>}
    <form id="explore-search-form" className="explore-search-box" method="get" action="/explorar" onSubmit={e=>{e.preventDefault();void search();}}>
     <div className="explore-search-top">
      <div className="explore-purpose" role="group" aria-label="Finalidade">{(["all","sale","rent"] as const).map(p=><button type="button" key={p} aria-pressed={draft.purpose===p} onClick={()=>field("purpose",p)}>{p==="all"?"Todos":p==="sale"?"Comprar":"Alugar"}</button>)}</div>
      <div className="explore-conversation"><SearchIcon/><input aria-label="Descreva o imóvel" name="q" placeholder="Ex.: Apartamento no Batel com 3 quartos…" value={draft.query} onChange={e=>field("query",e.target.value)} maxLength={400}/><VoiceSearch onText={v=>field("query",v.slice(0,400))}/></div>
      <button className="explore-search-submit" type="submit" disabled={pending}><SearchIcon/>{pending?"Buscando…":"Buscar imóveis"}</button>
     </div>
     <PublicSearchFilters draft={draft} regions={regions} field={field}/>
    </form>
    {hasFilters&&<div className="explore-applied" aria-label="Filtros aplicados">{recognized.map((s,i)=><span key={s+i}>{s}</span>)}<a href="/explorar">Limpar filtros</a></div>}
    {filters.query&&intent.empty&&<p className="explore-notice">Revise a descrição ou escolha os filtros desejados.</p>}
   </section>
   <section className="explore-inventory" aria-label="Resultados">
    <div className="explore-results-head"><div><h2>{hasFilters?"Resultados da busca":"Imóveis disponíveis"}</h2><p role="status">{result?total+" "+(total===1?"imóvel encontrado":"imóveis encontrados"):"Não foi possível carregar os imóveis"}</p></div><div className="nucleo-view-switch" role="group" aria-label="Visualização"><button type="button" aria-pressed={view==="list"} onClick={()=>changeView("list")}>Lista</button><button type="button" aria-pressed={view==="map"} onClick={()=>changeView("map")}>Mapa</button></div></div>
    {view==="map"?<PropertyMapView style={mapStyleUrl} intent={intent} initial={result} initialPage={page} region={intent.locations.length===1&&filters.location&&regions.some(r=>filters.location===r.city+", "+r.uf||filters.location===r.neighborhood+", "+r.city+", "+r.uf)?filters.location+", Brasil":intent.locations.length===1&&items[0]?[items[0].neighborhood,items[0].city,items[0].uf,"Brasil"].join(", "):""}/>:result===null?<div className="explore-empty"><SearchIcon/><h3>Não foi possível carregar os imóveis</h3><p>Tente novamente em instantes.</p><a href={exploreHref(filters,page,flowToken)}>Tentar novamente</a></div>:items.length?<div className="property-grid explore-listings">{items.map(p=><CatalogCard key={p.id+p.purpose} property={p} exploration/>)}</div>:<div className="explore-empty"><SearchIcon/><h3>Nenhum imóvel encontrado</h3><p>Experimente outra região ou ajuste os filtros.</p><a href="/explorar">Ver todos os imóveis</a></div>}
    {view==="list"&&last>1&&<nav className="catalog-pagination" aria-label="Paginação">{page>1&&<a className="panel-secondary" href={exploreHref(filters,page-1,flowToken)+(exploreHref(filters,page-1,flowToken).includes("?")?"&":"?")+"view=list"}>Anterior</a>}<span>Página {page} de {last}</span>{page<last&&<a className="panel-secondary" href={exploreHref(filters,page+1,flowToken)+(exploreHref(filters,page+1,flowToken).includes("?")?"&":"?")+"view=list"}>Próxima</a>}</nav>}
   </section>
  </div><footer className="site-footer"><span>núcleo.</span><span>© 2026 Núcleo</span></footer>
 </main>;
}
