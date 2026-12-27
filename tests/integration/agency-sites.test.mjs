import test from "node:test";
import assert from "node:assert/strict";
import {defaultSite,validSiteConfig,validSiteSlug,siteSearch,siteQueryHref,accentText} from "../../apps/web/src/lib/agency-sites.ts";
const config=defaultSite("Squadra Imobiliária");
const meta={config,organization_id:"fixture",regions:["Batel"],categories:["apartment","house"],hero_photo:null};
test("site configuration uses strict template data and a valid address",()=>{
 assert.equal(config.slug,"squadra-imobiliaria");assert.equal(validSiteConfig(config),true);
 for(const slug of ["admin","-test","a","a--b","evil/path"])assert.equal(validSiteSlug(slug),false);
 assert.equal(validSiteConfig({...config,script:"alert(1)"}),false);
 assert.equal(validSiteConfig({...config,accent:"url(x)"}),false);
 assert.equal(validSiteConfig({...config,title:"\u0000Invalid"}),false);
});
test("public search detects understood criteria and rejects contradiction",()=>{
 const result=siteSearch({q:"comprar apartamento no Batel com três quartos até 900 mil"},meta);
 assert.equal(result.filters.purpose,"sale");
 assert.equal(result.filters.category,"apartment");assert.equal(result.filters.beds,3);assert.equal(result.filters.max_price_cents,90000000);
 assert.equal(siteSearch({purpose:"rent",q:"comprar no Batel"},meta).filters.empty,true);
 assert.equal(siteSearch({q:"algo inexplicável"},meta).filters.empty,true);
 assert.match(siteQueryHref("/s/squadra",{...result.search,page:2}),/page=2/);
});
test("accent contrast switches text on light and dark backgrounds",()=>{
 assert.equal(accentText("#ffffff"),"#111111");assert.equal(accentText("#000000"),"#ffffff");
});

import {sitePalette,siteContrast,siteThemeVars} from "../../apps/web/src/lib/agency-sites.ts";
import {professionalModelRoute} from "../../apps/web/src/lib/flow-model-route.ts";
test("brand colour changes entire theme while preserving readable text",()=>{
 for(const model of ["signature","essence","urban","elevate","living"]){
  for(const color of ["#000000","#ffffff","#f9a000","#e00000","#5d14d2","#006c47"]){
   const p=sitePalette(model,color);
   assert.equal(p.accent,color);
   assert.ok(siteContrast(p.accent,p.onaccent)>=4.5);
   for(const surface of [p.bg,p.panel,p.field,p.hero]){
    assert.ok(siteContrast(p.ink,surface)>=4.5,model+" "+color+" text");
    assert.ok(siteContrast(p.muted,surface)>=4.5,model+" "+color+" muted");
    assert.ok(siteContrast(p.accentInk,surface)>=4.5,model+" "+color+" accent");
   }
   assert.equal(siteThemeVars(model,color)["--site-bg"],p.bg);
   assert.notEqual(p.bg,sitePalette(model,"").bg);
  }
 }
});
test("site Flow uses configured description model when no specific site model exists",()=>{
 assert.deepEqual(professionalModelRoute("sites",{FLOW_DESCRIPTION_MODEL:"working-model"}),{model:"working-model",priceFeature:"description"});
 assert.deepEqual(professionalModelRoute("sites",{FLOW_DESCRIPTION_MODEL:"working-model",FLOW_SITES_MODEL:"specialized"}),{model:"specialized",priceFeature:"sites"});
 assert.deepEqual(professionalModelRoute("sites",{FLOW_OPENAI_MODEL:"global"}),{model:"global",priceFeature:"sites"});
});
test("header theme is optional and restricted to the three explicit modes",()=>{
 const cfg=defaultSite("Agency Example");
 for(const header of ["theme","light","dark"])assert.equal(validSiteConfig({...cfg,header}),true);
 for(const header of [null,"white","url(x)",{}])assert.equal(validSiteConfig({...cfg,header}),false);
 assert.equal(validSiteConfig(cfg),true);
});

import {curitibaNeighborhoods,siteLocationOptions,siteLocation} from "../../apps/web/src/lib/site-locations.ts";
test("site search exposes categories and location filters independently of stocked listings",()=>{
 const sparse={...meta,categories:["apartment"],regions:["Novo Mundo"]};
 const selection=siteSearch({category:"house",region:"Batel",purpose:"rent"},sparse);
 assert.equal(selection.search.category,"house");assert.equal(selection.search.region,"Batel");
 assert.equal(selection.filters.category,"house");assert.equal(selection.filters.region,"Batel");
 const city=siteSearch({category:"townhouse",region:"São José dos Pinhais"},sparse);
 assert.equal(city.search.region,"São José dos Pinhais");
 assert.match(siteQueryHref("/s/squadra",city.search),/region=S%C3%A3o\+Jos%C3%A9\+dos\+Pinhais/);
 assert.equal(siteSearch({category:"invalid",region:"\u0000bad"},sparse).search.category,"all");
 assert.equal(siteLocation("a".repeat(101)),"all");
 assert.equal(new Set(curitibaNeighborhoods).size,75);
 const options=siteLocationOptions(["Novo Mundo","Centro"],["São José dos Pinhais"]);
 assert.ok(options.includes("Batel")&&options.includes("Tatuquara")&&options.includes("São José dos Pinhais"));
 assert.equal(options.filter(v=>v==="Novo Mundo").length,1);
});
