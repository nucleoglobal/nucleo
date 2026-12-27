import type {Metadata} from "next";
import {notFound} from "next/navigation";
import {canonical,noIndex,onlyPagination,publicPageRobots,seoPagePath,validPage} from "../../lib/seo";
import {relatedLandings,seoLanding} from "../../lib/seo-server";
import {CatalogCard} from "../catalog-card";
import {JsonLd} from "./json-ld";
export type LandingProps={params:Promise<{city:string;filters?:string[]}>;searchParams:Promise<Record<string,string|string[]|undefined>>};
async function load(purpose:"sale"|"rent",props:LandingProps){
 const [{city,filters=[]},query]=await Promise.all([props.params,props.searchParams]);
 const page=validPage(query.page);if(!page)return null;
 const data=await seoLanding(purpose,city,filters.join("/"),page);
 return data?{...data,page,query}:null;
}
export async function landingMetadata(purpose:"sale"|"rent",props:LandingProps):Promise<Metadata>{
 const data=await load(purpose,props);if(!data)return {title:"Imóveis | Núcleo",robots:noIndex};
 const {scope,page,result,items,query}=data;
 const title=scope.title+(page>1?" – Página "+page:"")+" | Núcleo";
 const description="Encontre "+scope.title.toLowerCase()+". Confira imóveis publicados, compare ofertas e fale com imobiliárias no Núcleo.";
 return {title,description,robots:publicPageRobots(!!result&&items.length>0&&onlyPagination(query)),alternates:{canonical:canonical(seoPagePath(scope.path,page))},openGraph:{title,description,url:canonical(seoPagePath(scope.path,page)),type:"website",locale:"pt_BR",siteName:"Núcleo"}};
}
export async function LandingPage({purpose,props}:{purpose:"sale"|"rent";props:LandingProps}){
 const data=await load(purpose,props);if(!data)notFound();
 const {scope,items,result,page,regions}=data;
 if(result&&(!result.total||page>Math.ceil(result.total/24)))notFound();
 const more=relatedLandings(scope,regions,items);
 const url=canonical(scope.path);
 return <main className="portal public-portal explore-page explore-v2">{url&&items.length>0&&page===1&&<JsonLd data={{"@context":"https://schema.org","@type":"BreadcrumbList",itemListElement:[{"@type":"ListItem",position:1,name:"Núcleo",item:canonical("/")},{"@type":"ListItem",position:2,name:scope.title,item:url}]}}/>}<header className="topbar"><a className="brand" href="/">núcleo<span className="brand-dot">.</span></a><nav className="navigation" aria-label="Navegação principal"><a href={purpose==="sale"?"/comprar/curitiba":"/explorar?purpose=sale"}>Comprar</a><a href={purpose==="rent"?"/alugar/curitiba":"/explorar?purpose=rent"}>Alugar</a><a href="/explorar">Explorar</a></nav><a className="header-login" href="/conta">Minha conta</a></header>
 <div className="explore-shell"><section className="explore-search-zone"><nav className="detail-breadcrumb" aria-label="Localização da página"><a href="/">Início</a><span>/</span><a href={purpose==="sale"?"/comprar/curitiba":"/alugar/curitiba"}>Curitiba</a>{scope.neighborhood&&<><span>/</span><span>{scope.neighborhood}</span></>}</nav>
 <div className="explore-page-title"><h1>{scope.title}<span>.</span></h1><p>Confira imóveis publicados e compare ofertas de anunciantes no Núcleo.</p></div><a className="panel-secondary" href={"/explorar?"+new URLSearchParams({purpose,location:scope.location})}>Personalizar busca</a></section>
 <section className="explore-inventory" aria-label="Imóveis disponíveis"><div className="explore-results-head"><h2>Imóveis disponíveis</h2></div>
 {!result?<p className="explore-notice" role="status">Catálogo temporariamente indisponível. Tente novamente em instantes.</p>:items.length?<div className="property-grid explore-listings">{items.map(p=><CatalogCard key={p.id+p.purpose} property={p} exploration/>)}</div>:<p>Nenhum imóvel disponível nesta seleção.</p>}
 {result&&Math.ceil(result.total/24)>1&&<nav className="catalog-pagination" aria-label="Paginação">{page>1&&<a className="panel-secondary" href={seoPagePath(scope.path,page-1)}>Anterior</a>}<span>Página {page}</span>{page<Math.ceil(result.total/24)&&<a className="panel-secondary" href={seoPagePath(scope.path,page+1)}>Próxima</a>}</nav>}
 </section>{more.length>0&&<section className="seo-related"><h2>Explore outras opções em Curitiba</h2><nav aria-label="Regiões e tipos de imóveis">{more.map(([url,label])=><a key={url} href={url}>{label}</a>)}</nav></section>}</div>
 <footer className="site-footer"><span>núcleo.</span><a href="/avaliar">Avaliar meu imóvel</a></footer></main>;
}
