import test from "node:test";
import assert from "node:assert/strict";
import {readValuation,contactTerms} from "../../apps/web/src/lib/valuation.ts";
import {readFileSync} from "node:fs";
const fixture=()=>{const form=new FormData();for(const [k,v] of Object.entries({category:"apartment",purpose:"sale",city:"Curitiba",uf:"PR",neighborhood:"Água Verde",area:"85,5",bedrooms:"3",suites:"1",parking:"2"}))form.set(k,v);return form;};
test("valuation accepts precise area, optional fields and consistent suite count",()=>{const f=fixture();assert.equal(readValuation(f).area,85.5);f.set("suites","4");assert.equal(readValuation(f),null);f.set("suites","");assert.equal(readValuation(f).suites,null);f.set("area","Infinity");assert.equal(readValuation(f),null);});
test("portal valuation has clear contact scope and database enforcement",()=>{const sql=readFileSync(new URL("../../supabase/migrations/20261225003800_property_valuation.sql",import.meta.url),"utf8");assert.match(sql,/p_org is null and p_accept_contact is distinct from true/);assert.match(sql,/nucleo.is_control_founder\(\)/);assert.match(sql,/n>=5/);assert.match(sql,/distinct on\(group_id\)/);assert.match(sql,/c.revoked_at is null/);assert.match(contactTerms,/sem autorização específica/);assert.match(contactTerms,/cancelar/);});
