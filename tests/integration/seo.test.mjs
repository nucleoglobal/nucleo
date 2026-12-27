import test from "node:test";
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {landing,slugify,propertyPath,validPage,seoPagePath,onlyPagination,xmlEscape,sitemapCount,propertyTitle} from "../../apps/web/src/lib/seo.ts";
const regions=[{city:"Curitiba",uf:"PR",neighborhood:"Água Verde"},{city:"Curitiba",uf:"PR",neighborhood:"Batel"},{city:"São Paulo",uf:"SP",neighborhood:"Vila Mariana"}];
const read=p=>readFileSync(new URL("../../"+p,import.meta.url),"utf8");
test("SEO paths are restricted to known city, actual catalogue neighborhoods and supported categories",()=>{
 assert.equal(slugify("Água Verde"),"agua-verde");
 const result=landing("sale","curitiba",["agua-verde","apartamentos"],regions);
 assert.equal(result.path,"/comprar/curitiba/agua-verde/apartamentos");
 assert.equal(result.location,"Água Verde, Curitiba, PR");
 assert.equal(result.title,"Apartamentos à venda em Água Verde, Curitiba");
 assert.equal(landing("rent","curitiba",[],regions).title,"Imóveis para alugar em Curitiba");
 for(const filters of [["inventado"],["vila-mariana"],["batel","casas","extra"],["Batel"],["<script>"]])assert.equal(landing("sale","curitiba",filters,regions),null);
 assert.equal(landing("sale","sao-paulo",[],regions),null);
});
test("canonical property identity ignores advertiser, separates purposes, and escapes XML",()=>{
 assert.equal(propertyPath("abc","sale"),"/imovel/abc?purpose=sale");
 assert.notEqual(propertyPath("abc","sale"),propertyPath("abc","rent"));
 assert.equal(propertyTitle({category:"apartment",bedrooms:2,purpose:"sale",neighborhood:"Batel",city:"Curitiba",area:80}),"Apartamento com 2 quartos à venda em Batel, Curitiba · 80 m²");
 assert.equal(xmlEscape("a&b<>"),"a&amp;b&lt;&gt;");
 assert.equal(sitemapCount(100001),101);
 assert.equal(sitemapCount(0),0);
});
test("only curated routes and valid pagination are eligible; no arbitrary search indexing",()=>{
 assert.equal(validPage(undefined),1);
 assert.equal(validPage("2"),2);
 for(const value of ["0","01","-1","1e4",["2"],"416668"])assert.equal(validPage(value),null);
 assert.equal(onlyPagination({page:"2",utm_source:"campaign"}),true);
 assert.equal(onlyPagination({q:"apartamento",flow:"token"}),false);
 assert.equal(seoPagePath("/comprar/curitiba",2),"/comprar/curitiba?page=2");
 assert.match(read("apps/web/src/app/explorar/page.tsx"),/onlyPagination\(params\)&&page===1/);
 assert.match(read("apps/web/src/app/imovel/[id]/page.tsx"),/publicPageRobots\(!qp.advertiser/);
});
test("sitemap uses only anonymous public catalog; private surfaces retain noindex; development is opt-in disabled",()=>{
 const sitemap=read("apps/web/src/app/sitemaps/[id]/route.ts");
 assert.match(sitemap,/publicCatalog/);
 assert.match(sitemap,/if\(!origin\)return new Response\("Not found"/);
 assert.doesNotMatch(sitemap,/authClient|service_role|listing_private|demonstracao/);
 assert.match(read("apps/web/src/app/robots.ts"),/disallow:"\/"/);
 assert.match(read("apps/web/src/app/layout.tsx"),/robots: \{ index: false, follow: false \}/);
 assert.match(read("apps/control/next.config.ts"),/noindex, nofollow/);
 assert.match(read("apps/web/src/lib/seo.ts"),/if\(!publicIndexing\(\)\)return null/);
 assert.match(read("apps/web/src/app/s/[slug]/page.tsx"),/robots:noIndex/);
 assert.match(read("apps/web/next.config.ts"),/avaliar\/:path/);
});
