import test from "node:test";
import assert from "node:assert/strict";
import {parseSiteDemoQuery,filterSiteDemoRows} from "../../apps/web/src/lib/site-demo-search.ts";
const regions=["Batel","Água Verde"];
const data=[{purpose:"sale",category:"Apartamento",region:"Batel",title:"Apartamento",price:890000,beds:3,parking:2,area:112},{purpose:"rent",category:"Apartamento",region:"Água Verde",title:"Apartamento",price:3200,beds:2,parking:1,area:76}];
test("conversational demo detects region, purpose, bedrooms and budget",()=>{
 const p=parseSiteDemoQuery("Quero comprar apartamento no Batel de três quartos até 900 mil",regions);
 assert.equal(p.region,"Batel");assert.equal(p.beds,3);assert.equal(p.maxPrice,900000);assert.equal(p.purpose,"sale");
 assert.equal(filterSiteDemoRows(data,{purpose:"all",region:"all",query:"Quero comprar apartamento no Batel de três quartos até 900 mil"},regions).rows.length,1);
});
test("unknown queries and contradictory filters do not fabricate results",()=>{
 assert.equal(filterSiteDemoRows(data,{purpose:"all",region:"all",query:"alguma coisa"},regions).rows.length,0);
 assert.equal(filterSiteDemoRows(data,{purpose:"rent",region:"all",query:"comprar no Batel"},regions).rows.length,0);
 assert.equal(filterSiteDemoRows(data,{purpose:"all",region:"all",query:""},regions).rows.length,2);
});
