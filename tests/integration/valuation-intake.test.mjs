import test from "node:test";
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {readValuationDetails,valuationPhoneValid,valuationPhotoSlots} from "../../apps/web/src/lib/valuation.ts";
test("valuation phone has mandatory valid digit count and photos use the established 25 slots",()=>{
 for(const phone of ["","---------","41999","(41) x99999-9999"])assert.equal(valuationPhoneValid(phone),false);
 for(const phone of ["41999999999","(41) 99999-9999","+55 (41) 99999-9999"])assert.equal(valuationPhoneValid(phone),true);
 assert.equal(valuationPhotoSlots.length,25);assert.equal(valuationPhotoSlots.at(-1),"25");
});
test("valuation intake contains bounded allowlisted additional details",()=>{
 const f=new FormData();f.set("street","Rua privada");f.set("condo_features","Piscina e SPA");f.set("actor_id","fake");assert.deepEqual(readValuationDetails(f),{street:"Rua privada",condo_features:"Piscina e SPA"});
 f.set("notes","x".repeat(1501));assert.equal(readValuationDetails(f),null);
});
test("new valuation storage is private and Control reads only active authorized requests",()=>{
 const sql=readFileSync(new URL("../../supabase/migrations/20261225004000_valuation_intake_and_private_photos.sql",import.meta.url),"utf8");
 assert.match(sql,/p_phone is null or length\(regexp_replace/);assert.match(sql,/'nucleo-valuation-photos','nucleo-valuation-photos',false,5242880/);assert.match(sql,/c.revoked_at is null and c.recipient='nucleo' and nucleo.is_control_founder\(\)/);
 const action=readFileSync(new URL("../../apps/web/src/app/avaliar/actions.ts",import.meta.url),"utf8");
 assert.match(action,/sanitizePhoto\(/);assert.match(action,/nucleo_valuation_photo_can_upload/);assert.match(action,/upsert:false/);
});
