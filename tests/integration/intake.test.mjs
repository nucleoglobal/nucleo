import test from "node:test";
import assert from "node:assert/strict";
import {parseIntake,photoSignature,photoSlots} from "../../apps/web/src/lib/intake.ts";
const valid=()=>{const form=new FormData();for(const [k,v] of Object.entries({street:"Rua Teste",street_number:"123",neighborhood:"Centro",city:"Curitiba",uf:"PR",area_m2:"75,50",bedrooms:"2",suites:"1",condo_cents:"450,30",iptu_annual_cents:"0"}))form.set(k,v);return form;};
test("intake validates and preserves exact currency cents",()=>{const d=parseIntake(valid());assert.equal(d.area_m2,75.5);assert.equal(d.condo_cents,45030);assert.equal(d.iptu_annual_cents,0);});
test("invalid suites, UF and missing address are rejected",()=>{for(const [k,v] of [["suites","3"],["uf","XX"],["street",""],["postal_code","123"],["area_m2","-1"]]){const f=valid();f.set(k,v);assert.equal(parseIntake(f),null);}});
test("images require expected header and only twenty-five fixed slots",()=>{assert.equal(photoSignature(Uint8Array.from([255,216,255]),"image/jpeg"),true);assert.equal(photoSignature(Uint8Array.from([255,216,255]),"image/png"),false);assert.equal(photoSignature(Uint8Array.from([60,115,118,103]),"image/svg+xml"),false);assert.equal(photoSlots.length,25);assert.equal(photoSlots.at(-1),"25");});
test("extended private property fields preserve optional data and validate enumerations",()=>{
 const f=valid();for(const [k,v] of Object.entries({total_area_m2:"102,25",building_name:"Edifício Teste",floor:"0",furnishing:"partial",condition:"good",occupancy:"vacant",postal_code:"80240-000"}))f.set(k,v);
 const d=parseIntake(f);assert.equal(d.total_area_m2,102.25);assert.equal(d.floor,0);assert.equal(d.building_name,"Edifício Teste");assert.equal(d.furnishing,"partial");assert.equal(d.postal_code,"80240000");
 for(const [k,v] of [["floor","301"],["total_area_m2","-10"],["furnishing","wrong"],["occupancy","wrong"],["building_name","x".repeat(161)]]){const invalid=valid();invalid.set(k,v);assert.equal(parseIntake(invalid),null);}
});
