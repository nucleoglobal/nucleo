import test from "node:test";
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {platformOrigin,authDestination,authCallbackFallback,authCallbackNotice} from "../../apps/web/src/lib/auth/config.ts";
const read=p=>readFileSync(new URL("../../"+p,import.meta.url),"utf8");
test("production authentication uses only a trusted configured HTTPS origin",()=>{
 assert.equal(platformOrigin(undefined,"development"),"http://localhost:3000");
 assert.equal(platformOrigin("", "production"),null);
 for(const url of ["http://nucleo.example","https://user@nucleo.example","https://nucleo.example/path","https://nucleo.example/?x=1","https://nucleo.example/#x"])assert.equal(platformOrigin(url,"production"),null);
 assert.equal(platformOrigin("https://nucleo.example/","production"),"https://nucleo.example");
 assert.equal(authDestination("https://other.example"),"/conta");
 assert.equal(authDestination("redefinir"),"/redefinir-senha");
});
test("account recovery uses confirmed session and server-side validation",()=>{
 const s=read("apps/web/src/app/auth/actions.ts");
 assert.match(s,/resetPasswordForEmail/);assert.match(s,/updateUser\(\{password\}\)/);assert.match(s,/signOut\(\{scope:"global"\}\)/);
 assert.match(read("apps/web/src/app/redefinir-senha/page.tsx"),/email_confirmed_at/);
});
test("lead consent is atomic and bypass RPC is revoked; valuation delivery is private",()=>{
 const sql=read("supabase/migrations/20261225004400_production_hardening.sql");
 assert.match(sql,/p_accept_contact is distinct from true/);
 assert.match(sql,/revoke all on function nucleo.nucleo_crm_portal_interest/);
 assert.match(sql,/insert into nucleo.portal_contact_consents/);
 assert.match(sql,/is_control_founder\(\)/);
 assert.match(sql,/case when p_org is null then d.report else v.report end/);
 assert.match(sql,/revoke all on nucleo.valuation_deliveries/);
 assert.match(read("apps/web/src/app/avaliar/page.tsx"),/v.delivered_at\?v.report:null/);
});
import {recoveryProof,validRecoveryProof} from "../../apps/web/src/lib/auth/recovery.ts";
test("password recovery proof is session-bound and expires",()=>{
 const now=Date.now(),secret="test-only-secret-with-at-least-32-characters",p=recoveryProof("session-a",now,secret);
 assert.equal(validRecoveryProof(p,"session-a",now,secret),true);
 assert.equal(validRecoveryProof(p,"session-b",now,secret),false);
 assert.equal(validRecoveryProof(p,"session-a",now+901000,secret),false);
 assert.equal(validRecoveryProof(p.slice(0,-1)+"x","session-a",now,secret),false);
 assert.equal(validRecoveryProof(p,"session-a",now,"a-different-secret-at-least-32-characters"),false);
 assert.match(read("apps/web/src/app/auth/callback/route.ts"),/data.redirectType==="recovery"/);
});
import {publicIndexing,demosEnabled} from "../../apps/web/src/lib/public-release.ts";
test("public indexing is explicit and fake demo listings are unavailable in production",()=>{
 assert.equal(publicIndexing("production","true"),true);
 assert.equal(publicIndexing("production","false"),false);
 assert.equal(publicIndexing("development","true"),false);
 assert.equal(demosEnabled("production"),false);
 assert.equal(demosEnabled("development"),true);
});

test("email callback fallback does not falsely assert that signup failed or succeeded",()=>{
 const fallback=authCallbackFallback("avaliar");
 assert.equal(fallback,"/entrar?confirmacao=continuar&next=avaliar");
 assert.equal(authCallbackFallback("https://other.example"),"/entrar?confirmacao=continuar");
 assert.match(authCallbackNotice("continuar"),/entre com seu e-mail/);
 assert.equal(authCallbackNotice("erro"),authCallbackNotice("continuar"));
 assert.equal(authCallbackNotice("invalid"),undefined);
 assert.equal(authCallbackFallback("avaliar",true),"/entrar?confirmacao=recuperacao");
 assert.match(authCallbackNotice("recuperacao"),/Solicite um novo link/);
 const route=read("apps/web/src/app/auth/callback/route.ts");
 assert.match(route,/if\(!error&&data\.session\)/);
 assert.match(route,/authCallbackFallback\(next\)/);
 assert.match(route,/authCallbackFallback\(undefined,true\)/);
});
