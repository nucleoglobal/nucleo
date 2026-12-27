import test from "node:test";
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {orderReputation,scoreLabel,reputationPage} from "../../apps/web/src/lib/reputation.ts";
const sql=readFileSync(new URL("../../supabase/migrations/20261225004300_reputation.sql",import.meta.url),"utf8");
test("reputation ordering uses sample-adjusted ranking, unrated last and stable ties",()=>{
 const scarce={org_id:"a",count:1,average:5,rank:3.75};
 const trusted={org_id:"b",count:20,average:4.7,rank:4.46};
 const unrated={org_id:"c",count:0,average:null,rank:null};
 assert.ok(orderReputation(trusted,scarce)<0);
 assert.ok(orderReputation(scarce,unrated)<0);
 assert.equal(orderReputation(unrated,undefined),0);
 assert.equal(scoreLabel(4.5),"4,5");
 assert.equal(reputationPage("0"),1);
});
test("reputation persistence is private; public projection excludes author and lead identities",()=>{
 assert.match(sql,/unique nulls not distinct\(author_id,organization_id,member_id\)/);
 assert.match(sql,/l.customer_user_id=auth.uid\(\).*l.source='Portal'/);
 assert.match(sql,/e.event='first_contact'/);
 assert.match(sql,/revoke all on nucleo.reputation_reviews,nucleo.reputation_reports,nucleo.reputation_audit/);
 const publicRead=sql.split("create function public.nucleo_reputation_public(")[1].split("create function public.nucleo_reputation_report(")[0];
 assert.doesNotMatch(publicRead,/author_id|lead_id|\.email|\.phone/);
 assert.match(publicRead,/r.state='published'/);
 assert.match(publicRead,/r.response_state='published'/);
});
test("moderation is founder-only, audited, and cannot revive withdrawn reviews",()=>{
 const mod=sql.split("create function public.nucleo_control_reputation_moderate(")[1];
 assert.match(mod,/nucleo.is_control_founder\(\)/);
 assert.match(mod,/r.state='withdrawn'/);
 assert.match(mod,/insert into nucleo.reputation_audit/);
 assert.match(sql,/grant execute on function public.nucleo_reputation_summary\(uuid\[\]\),public.nucleo_reputation_public\(uuid,uuid,integer\) to anon,authenticated/);
});
