import test from "node:test";
import assert from "node:assert/strict";
import {parseBRL,isUuid,normalizePortfolioView} from "../../apps/web/src/lib/panel.ts";
test("parse BRL exactly in cents",()=>{
 for(const [input,expected] of [["450.000,00",45000000],["450000",45000000],["1,05",105],["1,5",150],["0,01",1]])assert.equal(parseBRL(input),expected);
});
test("reject ambiguous, negative, unsafe and invalid currency inputs",()=>{
 for(const value of ["0","-2","1.5","1,222","1e10","R$ 900","1,","90071992547409999","NaN",""])assert.equal(parseBRL(value),null);
});
test("workspace IDs must be UUIDs",()=>{
 assert.equal(isUuid("10000000-0000-4000-8000-000000000041"),true);
 assert.equal(isUuid("../conta"),false);
 assert.equal(isUuid(undefined),false);
});

test("portfolio view always starts with a valid filter, including stale client props",()=>{
 for(const value of [undefined,null,"","other","__proto__",["mine"]])assert.equal(normalizePortfolioView(value),"general");
 for(const value of ["general","mine","team"])assert.equal(normalizePortfolioView(value),value);
});
