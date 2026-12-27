import {amenityLabels,type Amenity} from "../lib/search-intent";
import {FavoriteButton} from "./favorites";
import Link from "next/link";
import {type CatalogProperty,formatPublicAddress} from "../lib/catalog";
import {categoryLabels,money} from "../lib/panel";
export function CatalogCard({property:p,exploration=false,advertiser}:{property:CatalogProperty;exploration?:boolean;advertiser?:string}){
 return <article className="property-card favorite-wrap"><Link className="property-card-link" href={"/imovel/"+p.id+"?purpose="+p.purpose+(advertiser?"&advertiser="+encodeURIComponent(advertiser):"")} aria-label={"Ver "+categoryLabels[p.category]+" em "+p.neighborhood}>
 <div className="property-preview">{p.cover_photo?<img className="catalog-cover" src={"/api/public-photo/"+p.cover_photo} alt={categoryLabels[p.category]+" em "+p.neighborhood+", "+p.city} loading="lazy"/>:<><span className="preview-tag">Sem fotos</span><div className="abstract-building" aria-hidden="true"><span/><span/><span/><span/><span/><span/></div></>}<span className="property-category">{categoryLabels[p.category]}</span></div>
 <div className="property-body">{exploration&&<p className="explore-card-title">{p.title||categoryLabels[p.category]+" em "+p.neighborhood}</p>}<p className="property-location">{p.address?formatPublicAddress(p.address):p.neighborhood+", "+p.city+"/"+p.uf} · {p.purpose==="sale"?"Venda":"Locação"}</p><h3>{p.advertiser_count>1&&!p.matched_offer_id&&<small>A partir de </small>}{money(p.price_cents)}{p.purpose==="rent"&&<small> / mês</small>}</h3><div className="property-specs">{p.bedrooms!==null&&<span>{p.bedrooms} quartos</span>}{exploration&&p.suites!=null&&p.suites>0&&<span>{p.suites} {p.suites===1?"suíte":"suítes"}</span>}{p.parking!==null&&<span>{p.parking} vagas</span>}{p.area!==null&&<span>{p.area} m²</span>}</div>{p.mentions&&p.mentions.length>0&&<p className="catalog-matches">No anúncio: {p.mentions.map(a=>amenityLabels[a as Amenity]).filter(Boolean).join(" · ")}</p>}<p className="advertisers">{p.advertiser_count} {p.advertiser_count===1?"anunciante":"anunciantes"} · Credencial verificada</p></div>
 </Link><FavoriteButton reference={p}/></article>;
}
