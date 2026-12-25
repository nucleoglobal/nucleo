import test from "node:test";
import assert from "node:assert/strict";
import {parseCatalogQuery,catalogHref} from "../../apps/web/src/lib/catalog.ts";
test("live catalog translates supported criteria without invented properties",()=>{
 const f=parseCatalogQuery("Apartamento no Água Verde com 3 quartos e 2 vagas até 900 mil");
 assert.equal(f.category,"apartment");assert.equal(f.location,"Água Verde");assert.equal(f.bedrooms,3);assert.equal(f.parking,2);assert.equal(f.price,90000000);
});
test("catalog links preserve search and pagination",()=>{
 const url=new URL(catalogHref({purpose:"rent",query:"Casa em Curitiba",page:2}),"http://localhost:3000");
 assert.equal(url.searchParams.get("purpose"),"rent");assert.equal(url.searchParams.get("q"),"Casa em Curitiba");assert.equal(url.searchParams.get("page"),"2");
});
