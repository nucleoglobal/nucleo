import test from "node:test";
import assert from "node:assert/strict";
import {normalizeCsv,parseCsv,csvColumns} from "../../apps/web/src/lib/import-csv.ts";
import {quotaValue,validProvider} from "../../apps/web/src/lib/integrations.ts";
const row=["OLD-01","Apartamento Centro","Apartamento","Venda","450.000,00","Rua Teste","12","Centro","Curitiba","PR","80000-000","","70","80","2","1","2","1","500,00","850,00",'"Descrição; com ponto e vírgula"',"Elevador"];
test("CSV migration parses Portuguese columns, commas and quoted newlines",()=>{
 const rows=normalizeCsv("\uFEFF"+csvColumns.join(";")+"\r\n"+row.join(";"));
 assert.equal(rows.length,1);assert.equal(rows[0].price_cents,45000000);assert.equal(rows[0].details.description,"Descrição; com ponto e vírgula");assert.equal(rows[0].details.condo_cents,50000);assert.equal(rows[0].external_ref,"OLD-01");assert.equal(rows[0].error,undefined);
 assert.deepEqual(parseCsv('a,b\n"um\ndois","x""y"'),[["a","b"],["um\ndois",'x"y']]);
});
test("CSV rejects invalid mapping and flags invalid rows without guessing",()=>{
 assert.throws(()=>normalizeCsv("a;b\n1;2"),/Colunas obrigatórias/);
 assert.throws(()=>parseCsv('a;b\n"broken'),/aspas/);
 const invalid=[...row];invalid[2]="constructor";
 assert.ok(normalizeCsv(csvColumns.join(";")+"\n"+invalid.join(";"))[0].error);
 const invalid2=[...row];invalid2[10]="123";
 assert.ok(normalizeCsv(csvColumns.join(";")+"\n"+invalid2.join(";"))[0].error);
});
test("contract quota accepts positive integers only; absence is distinct from invalid",()=>{
 assert.equal(quotaValue(""),null);assert.equal(quotaValue("12"),12);assert.equal(quotaValue("0"),undefined);assert.equal(quotaValue("1.5"),undefined);assert.ok(validProvider("zap"));assert.ok(!validProvider("__proto__"));
});

test("publication modalities have centrally defined labels and stable identifiers",async()=>{
 const {publicationTierKinds,publicationTierLabels}=await import("../../apps/web/src/lib/integrations.ts");
 assert.deepEqual(publicationTierKinds,["standard","highlight","premium"]);
 assert.deepEqual(publicationTierKinds.map(kind=>publicationTierLabels[kind]),["Anúncio normal","Destaque","Super destaque"]);
});
