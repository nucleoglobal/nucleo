import test from "node:test";
import assert from "node:assert/strict";
import {isAccountKind,validRegistration} from "../../apps/web/src/lib/auth/registration.ts";
test("only intended account kinds accepted",()=>{
  for(const kind of ["consumer","independent","company"]) assert.equal(isAccountKind(kind),true);
  for(const kind of ["admin","owner","service_role",null]) assert.equal(isAccountKind(kind),false);
});
test("company needs name; consumer does not",()=>{
  assert.equal(validRegistration("Ana","company",""),false);
  assert.equal(validRegistration("Ana","company","Imobiliária A"),true);
  assert.equal(validRegistration("Ana","consumer",""),true);
  assert.equal(validRegistration(" ","consumer",""),false);
});
