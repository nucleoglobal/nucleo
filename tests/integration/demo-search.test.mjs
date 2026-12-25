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
