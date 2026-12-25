import assert from "node:assert/strict";
import test from "node:test";
import {searchDemo} from "../../apps/web/src/lib/demo-search.ts";
test("demo search combines category, location, bedrooms and maximum price",()=>{
 const result=searchDemo("Apartamento no Água Verde, 3 quartos até 900 mil","sale");
 assert.deepEqual(result.properties.map(p=>p.id),["D01"]);
});
test("rent results are not mixed with sale results",()=>{
 const result=searchDemo("apartamento até 3 mil","rent");
 assert.deepEqual(result.properties.map(p=>p.id),["D06"]);
});
test("unsupported criteria are not claimed as matched",()=>{
 const result=searchDemo("próximo ao trabalho","sale");
 assert.equal(result.filters.length,0);
});
test("no match does not invent properties",()=>{
 const result=searchDemo("Casa no Batel até 100 mil","sale");
 assert.equal(result.properties.length,0);
});

test("explore separates featured and regular inventory without duplicates",async()=>{
 const {exploreDemo,demoProperties}=await import("../../apps/web/src/lib/demo-search.ts");
 const result=exploreDemo("all","all");
 assert.ok(result.featured.length>0);
 assert.equal(result.featured.length+result.regular.length,demoProperties.length);
 assert.equal(new Set([...result.featured,...result.regular].map(p=>p.id)).size,demoProperties.length);
});

test("featured region filters only highlights and leaves other properties available below",async()=>{
 const {exploreDemo}=await import("../../apps/web/src/lib/demo-search.ts");
 const result=exploreDemo("all","Água Verde");
 assert.ok(result.featured.every(p=>p.neighborhood==="Água Verde"));
 assert.ok(result.regular.some(p=>p.neighborhood==="Batel"));
 assert.equal(result.count,result.featured.length+result.regular.length);
});
