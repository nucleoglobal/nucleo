"use client";
import {useState,useEffect,type CSSProperties} from "react";
import {siteThemeVars,validSiteConfig,siteQueryHref,type SiteConfig,type SiteMeta,type SiteCatalog,type SiteSearch} from "../../../lib/agency-sites";
import {categoryLabels} from "../../../lib/panel";
import {LocationAutocomplete} from "../../components/location-autocomplete";
import {siteLocationOptions} from "../../../lib/site-locations";
import "./sites-premium.css";
import "./sites-layouts.css";
import panorama from "./panorama.module.css";
import {filterSiteDemoRows} from "../../../lib/site-demo-search";
import {FavoriteButton,FavoritesPanel} from "../../favorites";
import {intentLabels,type SearchIntent} from "../../../lib/search-intent";
import {requestFlowSearch} from "../../../lib/flow-search-client";
import {SiteHeroVideo} from "./site-hero-video";
import institutionalStyles from "./institutional.module.css";
import {InstitutionalCard} from "./institutional-card";
import {institutionalPhoneHref} from "../../../lib/site-institutional";
import {BrandLogo} from "./brand-logo";
import {VoiceSearch} from "./voice-search";
const models={
 panorama:{label:"Panorama",description:"Modelo principal",brand:"Horizonte",suffix:"IMÓVEIS",title:"Seu próximo endereço começa aqui.",subtitle:"Encontre imóveis que combinam com o seu momento.",hero:"signature",section:"Descubra seu próximo imóvel",cta:"Encontre seu imóvel",nav:["Comprar","Alugar","Imóveis"]},
 signature:{label:"Signature",description:"Alto padrão",brand:"Vértice",suffix:"PRIVATE ESTATES",title:"Imóveis que vão além do extraordinário.",subtitle:"Uma curadoria de residências exclusivas e endereços excepcionais.",hero:"signature",section:"Uma seleção singular",cta:"Conheça a coleção",nav:["Coleção","Comprar","Sobre nós"]},
 essence:{label:"Essence",description:"Residencial elegante",brand:"Casa Clara",suffix:"IMOBILIÁRIA",title:"O endereço de uma nova história.",subtitle:"Encontre um lugar que combina com a vida que você quer viver.",hero:"essence",section:"Imóveis escolhidos para você",cta:"Encontrar meu imóvel",nav:["Comprar","Alugar","Anunciar"]},
 urban:{label:"Urban",description:"Carteiras amplas",brand:"urbano.",suffix:"IMÓVEIS",title:"Sua cidade. Seu próximo endereço.",subtitle:"Explore os bairros e encontre imóveis do seu jeito.",hero:"urban",section:"Explore Curitiba",cta:"Buscar imóveis",nav:["Comprar","Alugar","Bairros"]},
 elevate:{label:"Elevate",description:"Lançamentos",brand:"Altora",suffix:"INCORPORADORA",title:"O futuro tem um novo endereço.",subtitle:"Arquitetura contemporânea, espaços que inspiram e uma nova perspectiva de morar.",hero:"elevate",section:"Nossos empreendimentos",cta:"Explorar lançamentos",nav:["Empreendimentos","Lançamentos","Sobre"]},
 living:{label:"Living",description:"Vendas e locações",brand:"bem morar",suffix:"IMOBILIÁRIA",title:"Mais do que uma casa, o seu lugar.",subtitle:"Encontre o espaço perfeito para os seus próximos capítulos.",hero:"living",section:"Encontre o seu próximo lar",cta:"Ver imóveis",nav:["Comprar","Alugar","Sobre nós"]},
} as const;
export type Model=keyof typeof models;
const modelKeys=Object.keys(models) as Model[];
const listings=[
 {id:"A",category:"Apartamento",photo:"interior",title:"Apartamento com vista",region:"Batel",purpose:"sale",price:890000,area:112,beds:3,parking:2},
 {id:"B",category:"Casa",photo:"residence",title:"Casa contemporânea",region:"Santa Felicidade",purpose:"sale",price:1850000,area:228,beds:4,parking:3},
 {id:"C",category:"Apartamento",photo:"essence",title:"Apartamento iluminado",region:"Água Verde",purpose:"rent",price:3200,area:76,beds:2,parking:1},
 {id:"D",category:"Casa",photo:"living",title:"Casa com jardim",region:"Santa Felicidade",purpose:"rent",price:4900,area:150,beds:3,parking:2},
 {id:"E",category:"Apartamento",photo:"elevate",title:"Residencial Horizonte",region:"Bigorrilho",purpose:"sale",price:1250000,area:138,beds:3,parking:2},
 {id:"F",category:"Apartamento",photo:"urban",title:"Residencial Jardim Urbano",region:"Cabral",purpose:"sale",price:750000,area:82,beds:2,parking:2},
] as const;
type Listing={id:string;portalId?:string;category:string;photo:string;photoUrl?:string|null;title:string;region:string;city?:string;purpose:"sale"|"rent";price:number;area:number;beds:number;parking:number;description?:string|null};
const demoRegions=[...new Set(listings.map(p=>p.region))];
const defaultSearch={purpose:"all",region:"all",category:"all",query:""};
const price=(n:number)=>n.toLocaleString("pt-BR",{style:"currency",currency:"BRL",maximumFractionDigits:0});
type AgencySiteView={meta:SiteMeta;catalog:SiteCatalog;search:SiteSearch;intent:SearchIntent;path:string;preview:boolean;portalOrigin?:string};
export function SiteGallery({initialModel="panorama",initialPresentation=false,site}:{initialModel?:Model;initialPresentation?:boolean;site?:AgencySiteView}){
 const [model,setModel]=useState<Model>(site?.meta.config.model??initialModel),[purpose,setPurpose]=useState(site?.search.purpose??"all"),[region,setRegion]=useState(site?.search.region??"all"),[category,setCategory]=useState(site?.search.category??"all"),[query,setQuery]=useState(site?.search.query??""),[applied,setApplied]=useState(site?.search??defaultSearch),[detail,setDetail]=useState<Listing|null>(null),[mobile,setMobile]=useState(false),[presenting,setPresenting]=useState(initialPresentation);
 const [searchPending,setSearchPending]=useState(false),[previewConfig,setPreviewConfig]=useState<SiteConfig|null>(null);
 useEffect(()=>{
  if(!site?.preview||window.parent===window)return;
  const receive=(event:MessageEvent)=>{if(event.origin!==window.location.origin||event.source!==window.parent||event.data?.type!=="nucleo-site-preview"||!validSiteConfig(event.data.config))return;setPreviewConfig(event.data.config);setModel(event.data.config.model);};
  window.addEventListener("message",receive);window.parent.postMessage({type:"nucleo-site-preview-ready"},window.location.origin);
  return ()=>window.removeEventListener("message",receive);
 },[site?.preview]);
 const displayConfig=previewConfig??site?.meta.config;
 const institutional=displayConfig?.institutional;
 const phoneHref=institutionalPhoneHref(institutional?.phone??"");
 const m=site?{...models[model],brand:displayConfig!.brand,suffix:"IMÓVEIS",title:displayConfig!.title,subtitle:displayConfig!.subtitle}:models[model];
 const regions=site?.meta.regions??demoRegions;
 const actualListings:Listing[]=site?.catalog.items.map(x=>({id:x.id+"-"+x.purpose,portalId:x.id,category:categoryLabels[x.category as keyof typeof categoryLabels]??x.category,photo:"",photoUrl:x.photo_id?"/api/public-photo/"+x.photo_id:null,title:x.title,region:x.neighborhood??"",city:x.city??"",purpose:x.purpose,price:x.price_cents/100,area:x.area_m2??0,beds:x.bedrooms??0,parking:x.parking??0,description:x.description}))??[];
 const locationOptions=siteLocationOptions(regions,actualListings.map(x=>x.city??""));
 const photo=site?site.meta.cover_id?"/api/site-cover/"+site.meta.cover_id:site.meta.hero_photo?"/api/public-photo/"+site.meta.hero_photo:null:"/demo-sites/"+m.hero+".jpg";
 const siteStyle=displayConfig?.accent?siteThemeVars(model,displayConfig.accent) as CSSProperties:undefined;
 const siteCategory=(label:string)=>Object.entries(categoryLabels).find(([,v])=>v===label)?.[0]??label;
 function go(next:Partial<SiteSearch>){if(site)location.assign(siteQueryHref(site.path,{...defaultSearch,page:1,...next}));}
 function selectModel(key:Model){setModel(key);setPurpose("all");setRegion("all");setCategory("all");setQuery("");setApplied(defaultSearch);setDetail(null);window.scrollTo({top:0,behavior:"instant"});}
 const ordered=(model==="elevate"?[listings[4],listings[5],listings[0]]:model==="signature"?[listings[1],listings[0],listings[4],listings[2],listings[3],listings[5]]:model==="living"?[listings[3],listings[2],listings[1],listings[0],listings[4],listings[5]]:listings);
 const result=filterSiteDemoRows(ordered,applied,regions);
 const items:Listing[]=site?actualListings:result.rows;const {parsed,unknown}=result;
 async function search(){if(site){if(searchPending)return;setSearchPending(true);const token=site.preview?undefined:query.trim()===site.search.query?site.search.flowToken:await requestFlowSearch(query.slice(0,300),site.meta.config.slug);go({purpose,region,category,query,flowToken:token});return;}setApplied({purpose,region,category,query});requestAnimationFrame(()=>document.getElementById("demo-catalog")?.scrollIntoView({behavior:"smooth"}));}
 function showPurpose(p:string){if(site){go({purpose:p});return;}setPurpose(p);setRegion("all");setCategory("all");setQuery("");setApplied({...defaultSearch,purpose:p});requestAnimationFrame(()=>document.getElementById("demo-catalog")?.scrollIntoView({behavior:"smooth"}));}
 function selectCategory(c:string){if(site){go({category:siteCategory(c)});return;}setPurpose("all");setRegion("all");setCategory(c);setQuery("");setApplied({...defaultSearch,category:c});requestAnimationFrame(()=>document.getElementById("demo-catalog")?.scrollIntoView({behavior:"smooth"}));}
 function togglePresentation(){setPresenting(v=>!v);setMobile(false);window.scrollTo({top:0,behavior:"instant"});}
 function nav(label:string){if(label==="Comprar"){showPurpose("sale");return;}if(label==="Alugar"){showPurpose("rent");return;}document.getElementById(label==="Sobre"||label==="Sobre nós"||label==="Anunciar"?"demo-about":"demo-catalog")?.scrollIntoView({behavior:"smooth"});}
 const heroVisual=<div className={"demo-hero-visual"+(model==="panorama"?" "+panorama.media:"")} style={model==="panorama"?{position:"absolute",inset:0,width:"100%",height:"100%",minHeight:0,margin:0,borderRadius:0,zIndex:0}:undefined}>{site?.meta.video_id?<SiteHeroVideo src={"/api/site-video/"+site.meta.video_id} poster={photo??undefined}/>:photo?<img className="demo-hero-photo" src={photo} alt={site?(site.meta.cover_id?"Imagem de capa":"Imóvel da carteira pública"):"Imagem ilustrativa de arquitetura residencial"}/>:<div className="agency-no-photo" aria-hidden="true"/>}{!site&&model==="urban"&&<img className="demo-hero-secondary" src="/demo-sites/elevate.jpg" alt="Imagem ilustrativa de edifício residencial"/>}</div>;
 const heroCopy=<div className="demo-hero-copy"><p className="demo-location demo-enter-location">{site?m.brand:model==="elevate"?"CURITIBA · PARANÁ":"IMÓVEIS EM CURITIBA"}</p><h1 className="demo-enter-title">{m.title}</h1><p className="demo-enter-sub">{m.subtitle}</p>{model==="signature"||model==="elevate"?<a className="demo-solid demo-hero-link" href="#demo-catalog">{m.cta} <span>↗</span></a>:null}</div>;
 const projectTag=!site&&model==="elevate"&&<div className="demo-project-tag"><strong>Horizonte</strong><span>Bigorrilho · Curitiba</span><span>3 suítes · 138 m²</span></div>;
 const searchForm=<form className="demo-search" onSubmit={e=>{e.preventDefault();search();}}>
     <div className="demo-search-top"><div><strong>Encontre seu próximo endereço</strong><span>Pesquise do seu jeito, por texto ou voz.</span></div></div>
     <div className="demo-query-field">
       <span className="demo-search-symbol" aria-hidden="true"/><input aria-label="Descreva o imóvel que procura" value={query} onChange={e=>setQuery(e.target.value)} placeholder="Ex.: Apartamento no Batel com 3 quartos até 900 mil" maxLength={300}/>
       <VoiceSearch onText={setQuery}/>
     </div>
     <div className="demo-search-filters">
     <label>Finalidade<span className="demo-select-wrap"><select value={purpose} onChange={e=>setPurpose(e.target.value)}><option value="all">Todas</option><option value="sale">Comprar</option><option value="rent">Alugar</option></select></span></label>
     <label>Tipo de imóvel<span className="demo-select-wrap"><select value={category} onChange={e=>setCategory(e.target.value)}><option value="all">Todos os tipos</option>{Object.entries(categoryLabels).map(([key,label])=><option key={key} value={site?key:label}>{label}</option>)}</select></span></label>
     <LocationAutocomplete className="demo-location-filter" inputClassName="demo-location-input" name="region" inline value={region==="all"?"":region} onChange={v=>setRegion(v||"all")} options={locationOptions.map(value=>({value,label:value,detail:""}))}/>
     <button className="demo-solid demo-search-submit" type="submit" disabled={searchPending}>{searchPending?"Buscando…":"Buscar imóveis"} <span>→</span></button>
     </div>
     <p className="demo-voice-disclosure">Ao ativar a voz, o serviço de reconhecimento do navegador pode processar o áudio. Revise o texto antes de buscar.</p>
    </form>;
 return <main className={"site-gallery"+(presenting||site?" is-presenting":"")}>
  {!site&&!presenting&&<><header className="gallery-bar"><a className="gallery-back" href="/painel">← Núcleo</a><div className="gallery-models" aria-label="Modelos de site">{modelKeys.map(key=><button key={key} aria-pressed={model===key} onClick={()=>selectModel(key)}><strong>{models[key].label}</strong><small>{models[key].description}</small></button>)}</div><div className="gallery-actions"><button className="gallery-device" type="button" onClick={()=>setMobile(v=>!v)} aria-pressed={mobile}>{mobile?"Desktop":"Celular"}</button><button className="gallery-present" type="button" onClick={togglePresentation}>Apresentar ↗</button></div></header>
  <div className="gallery-notice"><span>Prévia de site · {m.label}</span><span>Imóveis, marcas e valores fictícios · imagens ilustrativas</span></div></>}
  {!site&&presenting&&<button className="gallery-exit" onClick={togglePresentation} type="button" title="Voltar aos modelos" aria-label="Voltar aos modelos">←</button>}
  {site?.preview&&<div className="agency-preview-banner">Prévia privada · alterações não publicadas</div>}
  <div className={"demo-website"+(mobile?" device-mobile":"")+(site?" agency-live-site":"")+(displayConfig?.accent?" agency-custom-palette":"")} data-model={model} style={siteStyle}>
   <div className="agency-header-surface" data-tone={displayConfig?.header??"theme"}><header className="demo-nav"><a className="demo-brand" href="#demo-top">{site?.meta.logo_id?<BrandLogo key={site.meta.logo_id+model+(displayConfig?.accent??"")+(displayConfig?.header??"theme")} className="agency-brand-logo" src={"/api/site-logo/"+site.meta.logo_id} alt={m.brand}/>:<><strong>{m.brand}</strong><small>{m.suffix}</small></>}</a><nav aria-label="Navegação do modelo">{(site?["Comprar","Alugar","Imóveis"]:m.nav).map(label=><button key={label} onClick={()=>nav(label)}>{label}</button>)}</nav>{site&&!site.preview&&<FavoritesPanel scope={site.meta.config.slug} intent={site.intent} portalOrigin={site.portalOrigin}/>}{phoneHref&&institutional?<a className={"demo-contact "+institutionalStyles.headerPhone} style={{flexShrink:0,fontVariantNumeric:"tabular-nums"}} href={phoneHref} aria-label={"Ligar para "+m.brand+": "+institutional.phone}>{institutional.phone}</a>:<a className="demo-contact" href={site?"#demo-catalog":"#demo-about"}>{site?"Ver imóveis":"Fale conosco"} <span>↗</span></a>}</header></div>
   <section key={model} className={"demo-hero layout-"+model+(model==="panorama"?" "+panorama.hero:"")} style={model==="panorama"?{position:"relative",display:"grid",gridTemplateColumns:"minmax(0,1fr)",maxWidth:"none",width:"100%",margin:0,overflow:"hidden",isolation:"isolate",borderRadius:0}:undefined} id="demo-top">
    {model==="panorama"&&<>{heroVisual}<div className={"panorama-search-card "+panorama.card} style={{position:"relative",zIndex:2,width:"100%",maxWidth:520,minWidth:0,boxSizing:"border-box"}}>{heroCopy}{searchForm}</div></>}{model==="signature"&&<>{heroVisual}{heroCopy}{searchForm}</>}
    {model==="essence"&&<>{heroVisual}<div className="demo-cinematic-content">{heroCopy}{searchForm}</div></>}
    {model==="urban"&&<>{heroCopy}{searchForm}{heroVisual}</>}
    {model==="elevate"&&<><div className="demo-editorial-scene">{heroVisual}{heroCopy}{projectTag}</div>{searchForm}</>}
    {model==="living"&&<><div className="demo-living-content">{heroCopy}{searchForm}</div>{heroVisual}</>}
   </section>
   {model==="urban"&&(!site||regions.length>0)&&<div className="demo-neighborhoods"><strong>Busque por bairro</strong>{(site?regions:["Batel","Água Verde","Bigorrilho","Cabral","Santa Felicidade"]).map(r=><button key={r} onClick={()=>{if(site){go({region:r});return;}setRegion(r);setQuery("");setCategory("all");setApplied({...defaultSearch,region:r});setPurpose("all");document.getElementById("demo-catalog")?.scrollIntoView({behavior:"smooth"});}}>{r} ↗</button>)}</div>}
   {!site&&(model==="essence"||model==="living"||model==="signature")&&<section className="demo-quick" aria-label="Explorar imóveis por categoria">
      <button onClick={()=>selectCategory("Apartamento")}><img src="/demo-sites/interior.jpg" alt=""/><span><strong>Apartamentos</strong><small>Explorar opções ↗</small></span></button>
      <button onClick={()=>selectCategory("Casa")}><img src="/demo-sites/living.jpg" alt=""/><span><strong>Casas</strong><small>Explorar opções ↗</small></span></button>
      <button onClick={()=>showPurpose("rent")}><img src="/demo-sites/essence.jpg" alt=""/><span><strong>Locação</strong><small>Explorar opções ↗</small></span></button>
     </section>}
   <section className="demo-catalog" id="demo-catalog">
    <div className="demo-section-heading"><div><h2>{applied.query||applied.category!=="all"||applied.purpose!=="all"||applied.region!=="all"?"Resultados da sua busca":m.section}</h2></div><button onClick={()=>{if(site){go({});return;}setPurpose("all");setRegion("all");setCategory("all");setQuery("");setApplied(defaultSearch);}}>Todos os imóveis ↗</button></div>
    {site&&<p className="agency-result-count">{site.catalog.total} imóvel(is) disponível(is)</p>}{site&&site.search.query&&<p className="demo-search-summary" role="status">{site.intent.empty?"Revise os critérios da busca.":intentLabels(site.intent).join(" · ")}</p>}{!site&&applied.query&&<div className="demo-search-summary" role="status"><strong>{items.length} resultado(s)</strong>{parsed.features.map(f=><span key={f}>{f}</span>)}<small>{unknown?"Não reconhecemos os critérios. Experimente bairro, tipo, quartos, vagas ou orçamento.":"Busca demonstrativa por critérios reconhecidos; outros detalhes ainda não são avaliados."}</small></div>}
    {items.length===0?<p className="demo-empty">{site?"Nenhum imóvel publicado corresponde à busca.":"Nenhum imóvel de exemplo corresponde à busca."}</p>:<div className="demo-listings">{items.map(p=><div className="favorite-wrap site-favorite-wrap" key={p.id}><button className="demo-listing" onClick={()=>setDetail(p)}><div className="demo-listing-photo">{site?p.photoUrl?<img src={p.photoUrl} alt={"Foto de "+p.title} loading="lazy"/>:<div className="agency-empty-image">Sem foto</div>:<img src={"/demo-sites/"+p.photo+".jpg"} alt="Fotografia ilustrativa"/>}<span>{p.purpose==="sale"?"Venda":"Locação"}</span></div><div className="demo-listing-copy"><small>{[p.region,site?p.city:"Curitiba"].filter(Boolean).join(" · ")}</small><h3>{p.title}</h3><div className="demo-listing-spec">{p.area>0&&<span>{p.area} m²</span>}{p.beds>0&&<span>{p.beds} quartos</span>}{p.parking>0&&<span>{p.parking} {p.parking===1?"vaga":"vagas"}</span>}</div><div className="demo-listing-price"><strong>{price(p.price)}{p.purpose==="rent"&&" / mês"}</strong><span aria-hidden="true">↗</span></div></div></button>{site&&!site.preview&&p.portalId&&<FavoriteButton scope={site.meta.config.slug} reference={{id:p.portalId,purpose:p.purpose}}/>}</div>)}</div>}
   {site&&site.catalog.total>24&&<nav className="agency-pages" aria-label="Páginas de imóveis">{site.search.page>1&&<a href={siteQueryHref(site.path,{...site.search,page:site.search.page-1})}>← Anterior</a>}<span>Página {site.search.page} de {Math.ceil(site.catalog.total/24)}</span>{site.search.page*24<site.catalog.total&&<a href={siteQueryHref(site.path,{...site.search,page:site.search.page+1})}>Próxima →</a>}</nav>}
   </section>
   {site&&institutional&&<InstitutionalCard data={institutional} brand={m.brand} logoId={site.meta.logo_id}/>}
   {!site&&<section className="demo-about" id="demo-about"><img src="/demo-sites/interior.jpg" alt="Ambiente interno ilustrativo"/><div><p>{m.brand}</p><h2>Vamos encontrar o seu próximo endereço?</h2><p>Atendimento personalizado para comprar, vender ou alugar em Curitiba.</p><a className="demo-solid" href="#demo-top">Voltar à busca ↑</a></div></section>}
   <footer className="demo-footer">{site?.meta.logo_id?<BrandLogo key={site.meta.logo_id+model+(displayConfig?.accent??"")} className="agency-footer-logo" src={"/api/site-logo/"+site.meta.logo_id} alt={m.brand}/>:<strong>{m.brand}</strong>}<span>{site?"Desenvolvido com Núcleo Sites":"Site demonstrativo · Núcleo Sites"}</span><a href="#demo-top">Início ↑</a></footer>
   {detail&&<div className="demo-modal-backdrop" onClick={()=>setDetail(null)}><section className="demo-modal" role="dialog" aria-modal="true" aria-label={site?"Detalhes do imóvel":"Detalhes do imóvel de exemplo"} onClick={e=>e.stopPropagation()}><button className="demo-close" onClick={()=>setDetail(null)} aria-label="Fechar">×</button>{site?detail.photoUrl?<img src={detail.photoUrl} alt={"Foto de "+detail.title}/>:null:<img src={"/demo-sites/"+detail.photo+".jpg"} alt="Imagem ilustrativa"/>}<div><small>{[detail.region,site?detail.city:"Curitiba"].filter(Boolean).join(" · ")}</small><h2>{detail.title}</h2><strong>{price(detail.price)}{detail.purpose==="rent"&&" / mês"}</strong><p>{[detail.area>0?detail.area+" m²":"",detail.beds>0?detail.beds+" quartos":"",detail.parking>0?detail.parking+(detail.parking===1?" vaga":" vagas"):""].filter(Boolean).join(" · ")}</p><p>{site?detail.description:"Imóvel fictício para demonstrar a experiência de navegação."}</p>{site&&!site.preview&&<a className="demo-solid" href={(site.portalOrigin??"")+"/imovel/"+detail.portalId+"?purpose="+detail.purpose+"&advertiser="+site.meta.organization_id}>Ver anúncio e solicitar atendimento ↗</a>}<button className="demo-solid" onClick={()=>setDetail(null)}>Voltar à seleção</button></div></section></div>}
  </div>
 </main>;
}
