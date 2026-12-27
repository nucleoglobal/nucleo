import test from "node:test";
import assert from "node:assert/strict";
import {parseSearchIntent,mergeIntent,validateIntent,emptyIntent} from "../../apps/web/src/lib/search-intent.ts";
import {compareRows,parseRefs} from "../../apps/web/src/lib/comparison.ts";
const regions=[{neighborhood:"Água Verde",city:"Curitiba",uf:"PR"},{neighborhood:"Batel",city:"Curitiba",uf:"PR"}];
test("rich intent recognizes multiple regions, purposes, suites, area and cents",()=>{
 const i=parseSearchIntent("Quero comprar apartamento no Água Verde ou Batel com três quartos, 2 vagas, uma suíte, 100 m², até 1,2 milhão com piscina e sacada",regions);
 assert.equal(i.purpose,"sale");assert.deepEqual(new Set(i.locations),new Set(["Água Verde","Batel"]));assert.equal(i.beds,3);assert.equal(i.parking,2);assert.equal(i.suites,1);assert.equal(i.area,100);assert.equal(i.maxPrice,120000000);assert.deepEqual(i.amenities,["pool","balcony"]);assert.ok(validateIntent(i));
});
test("location specificity and unrecognized locations do not widen results",()=>{
 assert.deepEqual(parseSearchIntent("Apartamento no Batel em Curitiba",regions).locations,["Batel"]);
 assert.deepEqual(parseSearchIntent("Casa no bairro inexistente com piscina",regions).locations,["bairro inexistente"]);
 assert.equal(mergeIntent(parseSearchIntent("comprar casa",regions),{purpose:"rent"}).empty,true);
 assert.equal(parseSearchIntent("palavras sem relação",regions).empty,true);
});
const a={id:"00000000-0000-4000-8000-000000000001",purpose:"sale",category:"apartment",title:"A",neighborhood:"Batel",city:"Curitiba",uf:"PR",price_cents:90000000,bedrooms:3,parking:2,suites:1,area:100,condo_cents:null,iptu_annual_cents:null,advertiser_id:"x",advertiser_name:"A",mentions:["pool"],photo_id:null};
test("comparison uses stated preferences including missing evidence, not price alone",()=>{
 const b={...a,id:"00000000-0000-4000-8000-000000000002",price_cents:60000000,bedrooms:2,parking:null,mentions:[]};
 const i=parseSearchIntent("3 quartos, 2 vagas, com piscina e até 1 milhão",regions);
 const r=compareRows([b,a],i);assert.equal(r[0].row.id,a.id);assert.equal(r[0].match,4);assert.equal(r[1].match,1);assert.equal(r[1].checks.find(c=>c.label==="Vagas").status,"unknown");
 assert.equal(compareRows([a,b],emptyIntent())[0].total,0);
 const mixed=compareRows([a,{...b,purpose:"rent"}],i);assert.equal(mixed[0].total,3);
});
test("stored selection deduplicates and validates references only",()=>{assert.deepEqual(parseRefs(JSON.stringify([a,a,{id:"wrong",purpose:"sale"}])),[{id:a.id,purpose:"sale"}]);});
import {readExploreFilters,applyExploreFilters,exploreHref} from "../../apps/web/src/lib/explore-filters.ts";
test("explicit exploration filters are validated, combined and preserved in pagination",()=>{
 const f=readExploreFilters({purpose:"sale",location:"Batel, Curitiba, PR",category:"apartment",beds:"3",parking:"2",suites:"1",area:"100",maxPrice:"950000"});
 const i=applyExploreFilters(parseSearchIntent("2 quartos até 1 milhão"),f);
 assert.equal(i.purpose,"sale");assert.deepEqual(i.categories,["apartment"]);assert.deepEqual(i.locations,["Batel, Curitiba, PR"]);assert.equal(i.beds,3);assert.equal(i.parking,2);assert.equal(i.suites,1);assert.equal(i.area,100);assert.equal(i.maxPrice,95000000);
 const p=new URL(exploreHref(f,2),"https://example.test").searchParams;
 assert.equal(p.get("page"),"2");assert.equal(p.get("beds"),"3");assert.equal(p.get("maxPrice"),"950000");assert.equal(p.get("location"),f.location);
 assert.equal(readExploreFilters({beds:"-1",parking:["2"],maxPrice:"1e30",category:"bad"}).beds,"");
 assert.equal(applyExploreFilters(parseSearchIntent("alugar casa"),f).empty,true);
});
test("city selection intersects text neighborhood instead of widening or rejecting it",()=>{
 const f=readExploreFilters({location:"Curitiba, PR",purpose:"sale"});
 const i=applyExploreFilters(parseSearchIntent("Apartamento no Batel",regions),f,regions);
 assert.deepEqual(i.locations,["Batel, Curitiba, PR"]);assert.equal(i.empty,false);
});

import {searchLocationRegions,curitibaNeighborhoods,siteLocationOptions} from "../../apps/web/src/lib/site-locations.ts";
import {readFileSync} from "node:fs";
test("public location choices do not shrink with empty or sparse inventory",()=>{
 const defaults=searchLocationRegions([]);
 assert.equal(defaults.length,75);
 assert.deepEqual(new Set(defaults.map(r=>r.neighborhood)),new Set(curitibaNeighborhoods));
 const sparse=searchLocationRegions([{neighborhood:"agua verde",city:"curitiba",uf:"pr"},{neighborhood:"Centro",city:"Pinhais",uf:"PR"}]);
 assert.equal(sparse.length,76);
 assert.ok(sparse.some(r=>r.neighborhood==="Água Verde"&&r.city==="Curitiba"));
 assert.ok(sparse.some(r=>r.neighborhood==="Centro"&&r.city==="Pinhais"));
 assert.ok(sparse.some(r=>r.neighborhood==="Centro"&&r.city==="Curitiba"));
 assert.ok(siteLocationOptions([]).includes("Tatuquara"));
 const f=readExploreFilters({location:"Curitiba, PR"});
 const intent=applyExploreFilters(parseSearchIntent("Casa no Tatuquara",defaults),f,defaults);
 assert.deepEqual(intent.locations,["Tatuquara, Curitiba, PR"]);
 assert.equal(intent.empty,false);
});
test("all portal search entry points share the inventory-independent reference, not the SEO source",()=>{
 for(const path of ["app/page.tsx","app/explorar/page.tsx","app/api/search/interpret/route.ts"]){
  assert.match(readFileSync(new URL("../../apps/web/src/"+path,import.meta.url),"utf8"),/publicSearchRegions\(/);
 }
 assert.match(readFileSync(new URL("../../apps/web/src/app/public-search-filters.tsx",import.meta.url),"utf8"),/portalLocationOptions\(regions\)/);
 assert.match(readFileSync(new URL("../../apps/web/src/lib/seo-server.ts",import.meta.url),"utf8"),/cache\(publicRegions\)/);
});

import {portalLocationOptions,locationSuggestions} from "../../apps/web/src/lib/location-suggestions.ts";
test("location autocomplete suggests matching neighborhoods before secondary matches, ignoring accents",()=>{
 const options=portalLocationOptions([]);
 assert.equal(options.length,76);
 assert.deepEqual(locationSuggestions(options,"Lind").map(o=>o.label),["Lindóia"]);
 assert.equal(locationSuggestions(options,"agua")[0].value,"Água Verde, Curitiba, PR");
 assert.equal(locationSuggestions(options,"l")[0].label,"Lamenha Pequena");
 assert.equal(locationSuggestions(options,"curitiba")[0].value,"Curitiba, PR");
 assert.deepEqual(locationSuggestions(options,""),[]);
 assert.deepEqual(locationSuggestions(options,"zzzzzz"),[]);
 assert.ok(locationSuggestions(options,"Batel",1).length===1);
});
test("structured count controls stop at three while voice and typed descriptions retain precise counts",()=>{
 const f=readExploreFilters({beds:"5",parking:"7",suites:"4"});
 assert.deepEqual([f.beds,f.parking,f.suites],["3","3","3"]);
 const i=applyExploreFilters(parseSearchIntent("Casa com 5 quartos e 4 vagas"),f);
 assert.equal(i.beds,5);assert.equal(i.parking,4);assert.equal(i.suites,3);
});
