import {publicCatalog} from "../../../lib/catalog-server";
import {propertyPath,seoOrigin,sitemapUrl,xmlDoc,SITEMAP_BATCH,SITEMAP_SHARD} from "../../../lib/seo";
import {isUuid} from "../../../lib/panel";
export const dynamic="force-dynamic";
export async function GET(_request:Request,{params}:{params:Promise<{id:string}>}){
 const origin=seoOrigin();if(!origin)return new Response("Not found",{status:404});
 const {id}=await params;
 let urls:string[]=[];
 if(id==="base.xml"){
  const [sale,rent]=await Promise.all([publicCatalog({location:"Curitiba, PR",purpose:"sale",limit:1}),publicCatalog({location:"Curitiba, PR",purpose:"rent",limit:1})]);
  if(!sale||!rent)return new Response("Catalog unavailable",{status:503});
  urls=["/","/explorar","/profissionais","/avaliacao-de-imovel/curitiba",...(sale.total?["/comprar/curitiba"]:[]),...(rent.total?["/alugar/curitiba"]:[])];
 }else{
  if(!/^(0|[1-9]\d{0,3})\.xml$/.test(id))return new Response("Not found",{status:404});
  const offset=Number(id.slice(0,-4))*SITEMAP_SHARD;
  const first=await publicCatalog({offset,limit:SITEMAP_BATCH});if(!first)return new Response("Catalog unavailable",{status:503});
  if(!first.items.length)return new Response("Not found",{status:404});
  const remaining=Math.min(SITEMAP_SHARD,Math.max(0,first.total-offset))-SITEMAP_BATCH;
  const pages=await Promise.all(Array.from({length:Math.max(0,Math.ceil(remaining/SITEMAP_BATCH))},(_,i)=>publicCatalog({offset:offset+(i+1)*SITEMAP_BATCH,limit:SITEMAP_BATCH})));
  if(pages.some(p=>!p))return new Response("Catalog unavailable",{status:503});
  urls=[first,...pages].flatMap(p=>p?.items??[]).filter(p=>isUuid(p.id)&&(p.purpose==="sale"||p.purpose==="rent")).map(p=>propertyPath(p.id,p.purpose));
 }
 return new Response(xmlDoc("urlset",[...new Set(urls)].map(path=>sitemapUrl(origin+path)).join("")),{headers:{"Content-Type":"application/xml; charset=utf-8","Cache-Control":"public, max-age=0, s-maxage=300"}});
}
