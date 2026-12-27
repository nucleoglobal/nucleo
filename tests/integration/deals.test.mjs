import test from "node:test";
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {dealFilterFor,dealPage,dealLocalDate,dealViewFor,normalizeExternalProperty} from "../../apps/web/src/lib/deals.ts";
test("deal filter and view sanitize untrusted URL parameters",()=>{
 assert.equal(dealFilterFor("closed"),"closed");
 assert.equal(dealFilterFor("__proto__"),"all");
 assert.equal(dealViewFor("agent","all"),"mine");
 assert.equal(dealPage("-1"),1);
 assert.equal(dealPage("2"),2);
 assert.equal(dealLocalDate("2026-12-25T10:00"),"2026-12-25T13:00:00.000Z");
 assert.equal(dealLocalDate("invalid"),null);
 assert.equal(dealLocalDate("2026-02-30T10:00"),null);
});
test("commercial tab and lead linkage are separate from CRM",()=>{
 const ui=readFileSync("apps/web/src/app/painel/panel-ui.tsx","utf8");
 const crm=readFileSync("apps/web/src/app/painel/crm/crm-ui.tsx","utf8");
 assert.match(ui,/deals:"Negócios"/);
 assert.match(crm,/dealLead:l.id/);
});

test("external property needs only a description, not a code or partner",()=>{
 assert.deepEqual(normalizeExternalProperty(" Apartamento Água Verde ","",""),{title:"Apartamento Água Verde",partner:null,reference:null});
 assert.deepEqual(normalizeExternalProperty("Casa"," Parceira "," X-123 "),{title:"Casa",partner:"Parceira",reference:"X-123"});
 assert.equal(normalizeExternalProperty("  ","",""),null);
 assert.equal(normalizeExternalProperty("Casa","","a".repeat(81)),null);
});
