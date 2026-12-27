import {publicCatalog} from "../../lib/catalog-server";
import {seoOrigin,sitemapCount,xmlDoc,xmlEscape} from "../../lib/seo";
export const dynamic="force-dynamic";
export async function GET(){
 const origin=seoOrigin();if(!origin)return new Response("Not found",{status:404});
 const result=await publicCatalog({limit:1});if(!result)return new Response("Catalog unavailable",{status:503});
 const entries=["base",...Array.from({length:sitemapCount(result.total)},(_,i)=>String(i))];
 return new Response(xmlDoc("sitemapindex",entries.map(id=>"<sitemap><loc>"+xmlEscape(origin+"/sitemaps/"+id+".xml")+"</loc></sitemap>").join("")),{headers:{"Content-Type":"application/xml; charset=utf-8","Cache-Control":"public, max-age=0, s-maxage=300"}});
}
