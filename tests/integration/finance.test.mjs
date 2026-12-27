import test from "node:test";
import assert from "node:assert/strict";
import {percentageBps,commissionPreview,commissionEstimate,financeView,financeMonth} from "../../apps/web/src/lib/finance.ts";
const rule={gross_rate_bps:600,tax_bps:1000,expense_bps:500,seller_bps:2000,captor_bps:3500,referrer_bps:0,manager_bps:0,director_bps:0};
test("percentages parse exact basis points and reject invalid values",()=>{
 assert.equal(percentageBps("35,25"),3525);assert.equal(percentageBps("100"),10000);
 for(const value of ["-5","100,01","1,001","NaN",""])assert.equal(percentageBps(value),null);
 assert.equal(financeView("other"),"");assert.equal(financeMonth("2026-12"),"2026-12");assert.equal(financeMonth("2026-17"),"");
});
test("commission preview matches SQL cent conservation",()=>{
 assert.equal(commissionEstimate(40000000,600),2400000);
 const v=commissionPreview(2400000,rule);
 assert.deepEqual(v,{gross:2400000,tax:240000,expense:120000,net:2040000,shares:{seller:408000,captor:714000,referrer:0,manager:0,director:0},allocated:1122000,company:918000});
 for(let gross=1;gross<101;gross++){
  const p=commissionPreview(gross,{...rule,tax_bps:5000,expense_bps:5000});
  assert.equal(p.tax+p.expense+p.allocated+p.company,gross);
  assert.ok(p.company>=0);
 }
 assert.equal(commissionPreview(0,rule),null);
});
