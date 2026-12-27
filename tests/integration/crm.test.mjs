import test from "node:test";
import assert from "node:assert/strict";
import {crmViewFor,crmFilterFor,elapsedLead} from "../../apps/web/src/lib/crm.ts";
test("personal CRM defaults and scope selectors",()=>{
 assert.equal(crmViewFor("agent","all"),"mine");
 assert.equal(crmViewFor("manager",undefined),"mine");
 assert.equal(crmViewFor("manager","team"),"team");
 assert.equal(crmViewFor("owner",undefined),"all");
 assert.equal(crmFilterFor("overdue"),"overdue");
 assert.equal(crmFilterFor("__proto__"),"all");
});
test("lead age display is deterministic",()=>{
 const t=Date.parse("2026-12-25T12:00:00Z");
 assert.equal(elapsedLead(new Date(t-16*60000).toISOString(),t),"16 min");
 assert.equal(elapsedLead(new Date(t-70*60000).toISOString(),t),"1 h");
});
test("manual WhatsApp links use only recognizable phone contacts",async()=>{
 const {whatsappContact}=await import("../../apps/web/src/lib/crm.ts");
 assert.equal(whatsappContact("(41) 99999-9999"),"https://wa.me/5541999999999");
 assert.equal(whatsappContact("+55 (41) 99999-9999"),"https://wa.me/5541999999999");
 assert.equal(whatsappContact("cliente@example.com"),null);
 assert.equal(whatsappContact("javascript:123456789"),null);
});
