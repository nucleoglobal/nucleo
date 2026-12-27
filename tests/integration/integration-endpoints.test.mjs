import test from "node:test";
import assert from "node:assert/strict";
import {integrationSpecs,sampleXml,integrationTestPath,integrationTestEvent,validIntegrationTestEvent} from "../../apps/web/src/lib/integration-test.ts";
test("sample XML is explicitly synthetic and separated by provider format",()=>{
  for(const p of ["zap","viva_real","olx"]){
    assert.match(sampleXml(p),/<ListingDataFeed/);
    assert.match(sampleXml(p),/TESTE-NUCLEO-001/);
    assert.match(sampleXml(p),/nao homologada/);
    assert.equal(integrationSpecs[p].group,true);
  }
  assert.match(sampleXml("chaves_na_mao"),/<Document>/);
  assert.match(sampleXml("chaves_na_mao"),/<referencia>TESTE-NUCLEO-001/);
  assert.equal(sampleXml("imovelweb"),null);
});
test("test endpoint addresses are scoped and distinct from production",()=>{
  assert.equal(integrationTestPath("org","zap","xml"),"/api/integracoes/teste/org/zap/xml");
  assert.notEqual(integrationTestPath("org","olx","leads"),integrationTestPath("another","olx","leads"));
});
test("test receiver rejects unexpected event fields and actual portal payloads",()=>{
  for(const kind of ["leads","relatorio"]){
    const event=integrationTestEvent(kind);
    assert.ok(validIntegrationTestEvent(kind,event));
    assert.ok(!validIntegrationTestEvent(kind,{...event,email:"test@example.invalid"}));
    assert.ok(!validIntegrationTestEvent(kind,{...event,test:false}));
    assert.ok(!validIntegrationTestEvent(kind,{originLeadId:"123"}));
    assert.ok(!validIntegrationTestEvent(kind,null));
    assert.ok(!validIntegrationTestEvent(kind,[event]));
  }
  assert.ok(!validIntegrationTestEvent("leads",integrationTestEvent("relatorio")));
});
