import Link from "next/link";
import {type CatalogProperty} from "../lib/catalog";
import {categoryLabels,money} from "../lib/panel";
export function CatalogCard({property:p}:{property:CatalogProperty}){
 return <article className="property-card"><Link className="property-card-link" href={"/imovel/"+p.id+"?purpose="+p.purpose} aria-label={"Ver "+categoryLabels[p.category]+" em "+p.neighborhood}>
 <div className="property-preview">{p.cover_photo?<img className="catalog-cover" src={"/api/public-photo/"+p.cover_photo} alt="" loading="lazy"/>:<><span className="preview-tag">Sem fotos</span><div className="abstract-building" aria-hidden="true"><span/><span/><span/><span/><span/><span/></div></>}<span className="property-category">{categoryLabels[p.category]}</span></div>
 <div className="property-body"><p className="property-location">{p.neighborhood}, {p.city}/{p.uf} · {p.purpose==="sale"?"Venda":"Locação"}</p><h3>{p.advertiser_count>1&&<small>A partir de </small>}{money(p.price_cents)}{p.purpose==="rent"&&<small> / mês</small>}</h3><div className="property-specs">{p.bedrooms!==null&&<span>{p.bedrooms} quartos</span>}{p.parking!==null&&<span>{p.parking} vagas</span>}{p.area!==null&&<span>{p.area} m²</span>}</div><p className="advertisers">{p.advertiser_count} {p.advertiser_count===1?"anunciante":"anunciantes"} · Credencial verificada</p></div>
 </Link></article>;
}
