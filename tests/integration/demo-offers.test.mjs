import assert from "node:assert/strict";
import test from "node:test";
import {findDemoProperty,demoOffersFor,sortDemoOffers,demoReputationScore} from "../../apps/web/src/lib/demo-offers.ts";

test("unknown demo property cannot produce a real listing",()=>{
  assert.equal(findDemoProperty("unknown"),undefined);
});
test("demo offers represent the same physical property, with distinct offers and minimum price",()=>{
  const property=findDemoProperty("D01");
  assert.ok(property);
  const offers=demoOffersFor(property);
  assert.equal(offers.length,property.advertiserCount);
  assert.equal(new Set(offers.map(o=>o.id)).size,offers.length);
  assert.equal(Math.min(...offers.map(o=>o.price)),property.price);
});
test("advertiser ordering supports price, reputation and review count without changing the original set",()=>{
  const offers=demoOffersFor(findDemoProperty("D01"));
  for(const order of ["price","reputation","reviews"]){
    const sorted=sortDemoOffers(offers,order);
    assert.deepEqual([...sorted.map(o=>o.id)].sort(),offers.map(o=>o.id).sort());
    if(order==="price") assert.ok(sorted.every((o,i)=>i===0||sorted[i-1].price<=o.price));
    if(order==="reputation") assert.ok(sorted.every((o,i)=>i===0||demoReputationScore(sorted[i-1])>=demoReputationScore(o)));
    if(order==="reviews") assert.ok(sorted.every((o,i)=>i===0||sorted[i-1].reviewCount>=o.reviewCount));
  }
});
