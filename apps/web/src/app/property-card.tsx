import Link from "next/link";
import type { DemoProperty } from "../lib/demo-search";

const brl = new Intl.NumberFormat("pt-BR", { style: "currency", currency: "BRL", maximumFractionDigits: 0 });

export function PropertyCard({property, featured=false}: {property: DemoProperty; featured?: boolean}) {
  return <article className={"property-card"+(featured?" is-featured":"")}>
    <Link href={`/imovel/${property.id}`} className="property-card-link" aria-label={`Ver ${property.category.toLowerCase()} em ${property.neighborhood}`}>
    <div className="property-preview">
      <span className="preview-tag">Imóvel fictício</span>
      {featured&&<span className="featured-tag">✧ Destaque</span>}
      <div className="abstract-building" aria-hidden="true"><span/><span/><span/><span/><span/><span/></div>
      <span className="property-category">{property.category}</span>
    </div>
    <div className="property-body">
      <p className="property-location">{property.neighborhood}, Curitiba · {property.purpose==="sale"?"Venda":"Locação"}</p>
      <h3>{brl.format(property.price)}{property.purpose==="rent"&&<small> / mês</small>}</h3>
      <div className="property-specs"><span>{property.bedrooms} quartos</span><span>{property.parking} vagas</span><span>{property.area} m²</span></div>
      <div className="property-features">{property.features.map(feature=><span key={feature}>{feature}</span>)}</div>
      <p className="advertisers">{property.advertiserCount} {property.advertiserCount===1?"anunciante fictício":"anunciantes fictícios"}</p>
    </div>
    </Link>
  </article>;
}
