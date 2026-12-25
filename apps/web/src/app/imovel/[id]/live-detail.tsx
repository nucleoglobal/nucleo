"use client";
import {useEffect,useState} from "react";
import {type CatalogDetail,type CatalogOffer} from "../../../lib/catalog";
import {categoryLabels,money} from "../../../lib/panel";
const photoUrl=(id:string)=>"/api/public-photo/"+id;
const enumLabel:Record<string,string>={none:"Sem mobília",partial:"Semimobiliado",full:"Mobiliado",new:"Novo",good:"Em bom estado",renovation:"Precisa de reforma",under_construction:"Em construção",vacant:"Desocupado",occupied:"Ocupado",rented:"Locado"};
function OfferContent({offer,p}:{offer:CatalogOffer;p:CatalogDetail}){
 const photos=offer.photos??[],[selected,setSelected]=useState(0);
 const active=photos[Math.min(selected,photos.length-1)];
 const specs=[["Quartos",offer.bedrooms??p.bedrooms],["Suítes",offer.suites],["Banheiros",offer.bathrooms],["Vagas",offer.parking??p.parking],["Área privativa",(offer.area??p.area)==null?null:(offer.area??p.area)+" m²"],["Área total",offer.total_area_m2==null?null:offer.total_area_m2+" m²"],["Mobília",offer.furnishing?enumLabel[offer.furnishing]:null],["Condição",offer.condition?enumLabel[offer.condition]:null],["Condomínio",offer.condo_cents==null?null:money(offer.condo_cents)+"/mês"],["IPTU",offer.iptu_annual_cents==null?null:money(offer.iptu_annual_cents)+"/ano"]].filter(([,value])=>value!==null&&value!==undefined);
 return <><div className="detail-media live-gallery">{active?<><img src={photoUrl(active)} alt={"Foto "+(selected+1)+" do imóvel"}/><span className="gallery-count">{selected+1} / {photos.length}</span>{photos.length>1&&<><button className="gallery-prev" aria-label="Foto anterior" onClick={()=>setSelected((selected+photos.length-1)%photos.length)}>‹</button><button className="gallery-next" aria-label="Próxima foto" onClick={()=>setSelected((selected+1)%photos.length)}>›</button></>}</>:<div className="live-no-photo">Nenhuma fotografia cadastrada</div>}</div>
 {photos.length>1&&<div className="gallery-thumbnails">{photos.map((id,i)=><button key={id} aria-label={"Ver foto "+(i+1)} aria-pressed={i===selected} onClick={()=>setSelected(i)}><img src={photoUrl(id)} alt="" loading="lazy"/></button>)}</div>}
 {offer.title&&<section className="detail-info"><h2>{offer.title}</h2><p className="panel-help">Anúncio de {offer.name}</p>{offer.description?<p className="public-description">{offer.description}</p>:<p>Descrição não informada pelo anunciante.</p>}</section>}
 <section className="detail-info"><h2>Características</h2><div className="detail-spec-grid">{specs.map(([label,value])=><div key={label}><strong>{value}</strong><span>{label}</span></div>)}</div>{offer.features&&<><h2 className="public-features-title">Diferenciais</h2><p className="public-description">{offer.features}</p></>}</section></>;
}
export function LiveDetail({property:p}:{property:CatalogDetail}){
 const [theme,setTheme]=useState<"dark"|"light">("dark");
 const [order,setOrder]=useState("price"),[advertiser,setAdvertiser]=useState(p.offers.find(o=>o.photos?.includes(p.cover_photo??""))?.id??p.offers[0]?.id);
 useEffect(()=>{const t=localStorage.getItem("nucleo-theme");if(t==="dark"||t==="light")setTheme(t);},[]);
 const offers=[...p.offers].sort((a,b)=>order==="name"?a.name.localeCompare(b.name,"pt-BR"):a.price_cents-b.price_cents||a.name.localeCompare(b.name,"pt-BR"));
 const selected=p.offers.find(o=>o.id===advertiser)??offers[0];
 return <main className="portal" data-theme={theme}><header className="topbar"><a className="brand" href="/"><span className="brand-mark"><i/><i/><i/></span>núcleo<span className="brand-dot">.</span></a><a className="header-login" href="/conta">Minha conta</a></header><div className="detail-container"><nav className="detail-breadcrumb"><a href="/">Início</a><span>/</span><a href="/explorar">Explorar</a><span>/</span><span>{p.neighborhood}</span></nav>
 <div className="detail-heading"><div><p className="section-kicker">{p.purpose==="sale"?"VENDA":"LOCAÇÃO"}</p><h1>{categoryLabels[p.category]} em {p.neighborhood}</h1><p>{p.city}/{p.uf}</p></div></div>
 <div className="detail-grid"><div>{selected&&<OfferContent key={selected.id} offer={selected} p={p}/>}</div>
 <aside className="detail-info catalog-offers"><p className="section-kicker">OFERTAS DISPONÍVEIS</p><h2>{p.advertiser_count>1?"A partir de ":""}{money(p.price_cents)}{p.purpose==="rent"?" / mês":""}</h2><p>{p.advertiser_count} {p.advertiser_count===1?"anunciante":"anunciantes"} para este imóvel. Selecione uma oferta para ver suas fotos e descrição.</p><label className="panel-field">Ordenar por<select value={order} onChange={e=>setOrder(e.target.value)}><option value="price">Menor preço</option><option value="name">Nome do anunciante</option></select></label>{offers.map(o=><article className={"panel-listing"+(selected?.id===o.id?" selected-offer":"")} key={o.id}><div className="listing-line"><div><h3>{o.name}</h3><p>Credencial verificada</p></div><strong>{money(o.price_cents)}</strong></div><button className="panel-secondary" aria-pressed={selected?.id===o.id} onClick={()=>setAdvertiser(o.id)}>{selected?.id===o.id?"Oferta selecionada":"Ver fotos e descrição"}</button></article>)}</aside></div></div></main>;
}
