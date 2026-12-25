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

test("professional badges reflect the actual organization credential and active status",async()=>{
 const {professionalStatus,isCredentialState}=await import("../../apps/web/src/lib/verification.ts");
 assert.equal(professionalStatus("verified",{kind:"company",state:"active"}).title,"Imobiliária verificada");
 assert.equal(professionalStatus("verified",{kind:"company",state:"pending"}).tone,"warning");
 assert.equal(professionalStatus("pending",{kind:"company",state:"pending"}).tone,"warning");
 assert.equal(professionalStatus("revoked",{kind:"company",state:"active"}).tone,"danger");
 assert.equal(professionalStatus(null,{kind:"company",state:"active"}).tone,"neutral");
 assert.equal(isCredentialState("verified"),true);
 assert.equal(isCredentialState("unknown"),false);
});
