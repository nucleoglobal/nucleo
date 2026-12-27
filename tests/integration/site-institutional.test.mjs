import test from "node:test";
import assert from "node:assert/strict";
import {defaultSite,validSiteConfig} from "../../apps/web/src/lib/agency-sites.ts";
import {emptyInstitutional,validInstitutional,formatInstitutionalPhone,formatInstitutionalCep,formatInstitutionalCnpj,institutionalPhoneHref,institutionalAddress} from "../../apps/web/src/lib/site-institutional.ts";
const data={...emptyInstitutional(),name:"Agência Exemplo",phone:"(41) 3333-3333",whatsapp:"(41) 99999-9999",email:"contato@example.test",street:"Rua Exemplo",number:"100",city:"Curitiba",uf:"PR",creci:"12345-J",cnpj:"12.345.678/0001-90",instagram:"exemplo",facebook:"exemplo",hours:"Seg. a sex."};
test("institutional is optional; strict typed data with independent header",()=>{
 const cfg=defaultSite("Agency Test");
 assert.ok(validSiteConfig(cfg));assert.ok(validSiteConfig({...cfg,institutional:data}));assert.ok(validSiteConfig({...cfg,institutional:data,header:"light"}));
 assert.ok(validInstitutional(emptyInstitutional()));
 for(const bad of [null,[],{}, {...data,private_notes:"x"},{...data,email:"a\n@b.test"},{...data,phone:"javascript:alert(1)"},{...data,instagram:"https://example.test"},{...data,uf:"XX"},{...data,city:123},{...data,name:"x".repeat(121)}])assert.equal(validSiteConfig({...cfg,institutional:bad}),false);
});
test("business formatting and links stay within a safe destination",()=>{
 assert.equal(formatInstitutionalPhone("+55 41 99999-9999"),data.whatsapp);
 assert.equal(formatInstitutionalPhone("4133333333"),data.phone);
 assert.equal(formatInstitutionalCep("80000000"),"80000-000");
 assert.equal(formatInstitutionalCnpj("12345678000190"),data.cnpj);
 assert.equal(formatInstitutionalCnpj("AB123CDE000190"),"AB.123.CDE/0001-90");
 assert.equal(institutionalPhoneHref(data.phone),"tel:+554133333333");
 assert.equal(institutionalPhoneHref(data.whatsapp,true),"https://wa.me/5541999999999");
 assert.equal(institutionalPhoneHref("javascript:alert(1)"),undefined);
 assert.equal(institutionalAddress(data),"Rua Exemplo, 100 · Curitiba / PR");
});
