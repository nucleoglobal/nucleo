import test from "node:test";
import assert from "node:assert/strict";
import {formatNumericEntry,finishNumericEntry,parseBrazilianDecimal} from "../../apps/web/src/lib/number-format.ts";
import {parseBRL} from "../../apps/web/src/lib/panel.ts";
test("Brazilian numeric entry groups whole reais immediately without dividing by 100",()=>{
 assert.equal(formatNumericEntry("450000"),"450.000");
 assert.equal(formatNumericEntry("550000,5"),"550.000,5");
 assert.equal(finishNumericEntry("550.000,5",2,true),"550.000,50");
 assert.equal(parseBRL(finishNumericEntry("450000",2,true)),45000000);
 assert.equal(formatNumericEntry(""),"");
 assert.equal(formatNumericEntry("1.234.567,89"),"1.234.567,89");
 assert.equal(formatNumericEntry("1000000",0),"1.000.000");
});
test("grouped decimal measurements preserve values and legacy decimal notation",()=>{
 assert.equal(parseBrazilianDecimal("1.234,56"),1234.56);
 assert.equal(parseBrazilianDecimal("1.000"),1000);
 assert.equal(parseBrazilianDecimal("85.5"),85.5);
 assert.equal(parseBrazilianDecimal("1.2.3"),null);
});
