import test from "node:test";
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
const read=(name)=>readFileSync(new URL("../../apps/web/src/app/"+name,import.meta.url),"utf8");
test("public portal opens in light mode independently of professional preferences",()=>{
 for(const file of ["portal.tsx","explorar/live-explore.tsx","explorar/explore.tsx","imovel/[id]/live-detail.tsx","imovel/[id]/property-detail.tsx","avaliar/valuation-ui.tsx","reputacao/reputation-ui.tsx"]){
  const source=read(file);
  assert.match(source,/public-portal/);
  assert.match(source,/useState(?:<"dark"\|"light">)?\("light"\)/);
  assert.match(source,/"nucleo-portal-theme"/);
  assert.doesNotMatch(source,/"nucleo-theme"/);
 }
 for(const file of ["painel/panel-ui.tsx","painel/imoveis/novo/create-ui.tsx","painel/imoveis/[id]/intake-ui.tsx"]){
  const source=read(file);
  assert.match(source,/"nucleo-theme"/);
  assert.doesNotMatch(source,/public-portal|nucleo-portal-theme/);
 }
 assert.match(read("globals.css"),/\.portal\.public-portal:not\(\[data-theme="dark"\]\)/);
 for(const file of ["seo-components/landing-page.tsx","avaliacao-de-imovel/curitiba/page.tsx","avaliar/page.tsx"]) assert.match(read(file),/public-portal/);
});
