import test from "node:test";
import assert from "node:assert/strict";
import {normalizeCnpj,validCreci} from "../../apps/web/src/lib/verification.ts";
test("supports numeric and alphanumeric CNPJ representation without claiming verification",()=>{
 assert.equal(normalizeCnpj("12.345.678/0001-90"),"12345678000190");
 assert.equal(normalizeCnpj("12.ABC.345/01DE-12"),"12ABC34501DE12");
 assert.equal(normalizeCnpj("12.ABC.345/01DE-AB"),null);
});
test("CRECI input requires a number; format is not verification",()=>{
 assert.equal(validCreci("12345-J"),true);
 assert.equal(validCreci("12345"),true);
 assert.equal(validCreci("ABC"),false);
 assert.equal(validCreci(""),false);
});
