import test from "node:test";
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {authDestination,authReturnTarget} from "../../apps/web/src/lib/auth/config.ts";
const read=(path)=>readFileSync(new URL("../../"+path,import.meta.url),"utf8");
const sql=read("supabase/migrations/20261225005200_professional_directory.sql");
test("directory uses verified organization ratings, includes unrated profiles and only published offers",()=>{
 assert.match(sql,/v.state='verified'/);
 assert.match(sql,/left join nucleo.reputation_reviews r on r.organization_id=e.id and r.member_id is null and r.state='published'/);
 assert.match(sql,/rank desc nulls last/);
 assert.match(sql,/nucleo.public_eligible_offers e where e.advertiser_id=p_org/);
 assert.match(sql,/limit 24 offset/);
});
test("general leads have consent, deduplication, internal assignment and autonomous routing",()=>{
 assert.match(sql,/p_accept_contact is distinct from true/);
 assert.match(sql,/directory_open_contact/);
 assert.match(sql,/recipient_kind='independent'/);
 assert.match(sql,/actor.role_key not in \('owner','administrator'\)/);
 assert.match(sql,/target.id is null/);
 assert.match(sql,/directory-new:/);
 assert.match(sql,/source='Diretório'/);
 assert.match(sql,/grant execute on function public.nucleo_directory_contact\(uuid,text,text,boolean\),public.nucleo_directory_assign\(uuid,uuid,bigint,uuid\) to authenticated/);
 const form=read("apps/web/src/app/profissionais/contact-form.tsx");
 assert.doesNotMatch(form,/name="target"|name="member"/);
 assert.match(form,/name="consent"/);
});
test("directory sign-in returns to an allowlisted recipient only",()=>{
 const target="profissionais/00000000-0000-4000-8000-000000000001";
 assert.equal(authDestination(target),"/"+target);
 assert.equal(authDestination("profissionais/../../admin"),"/conta");
 assert.equal(authReturnTarget("//example.com"),undefined);
 assert.equal(authDestination("avaliar"),"/avaliar");
});
test("directory notification extends the latest notification definition without dropping existing branches",()=>{
 const previous=read("supabase/migrations/20261225002700_professional_profiles.sql");
 const extract=(s)=>s.slice(s.indexOf("create or replace function nucleo.notification_candidates("),s.indexOf("end $$;",s.indexOf("create or replace function nucleo.notification_candidates("))+7);
 const actual=extract(sql);
 assert.match(actual,/'profile-name:'/);
 assert.match(actual,/'profile-result:'/);
 const withoutDirectory=actual.replace("select l.id,l.name,l.source,l.created_at","select l.id,l.name,l.created_at").replace(/  union all\n  select 'directory-new:'[^\n]*\n  from visible_leads l where l.source='Diretório'[^\n]*\n/,"");
 assert.equal(withoutDirectory,extract(previous),"Existing notification branches must be preserved exactly");
});
test("directory branding is public-only, bounded and reused on both directory views",()=>{
 const branding=read("supabase/migrations/20261225005300_directory_branding.sql");
 assert.match(branding,/cardinality\(p_orgs\) between 1 and 24/);
 assert.match(branding,/s.published is not null and s.published_logo_id is not null/);
 assert.match(branding,/nucleo.reputation_org_public\(s.organization_id\)/);
 assert.doesNotMatch(branding,/draft_logo_id|nucleo-profile-photos/);
 assert.match(read("apps/web/src/app/profissionais/page.tsx"),/<DirectoryAvatar name=\{p.name\} logoId=\{p.logo_id\}/);
 assert.match(read("apps/web/src/app/profissionais/[org]/page.tsx"),/<DirectoryAvatar name=\{d.name\} logoId=\{logos\[org\]\}/);
 assert.match(read("apps/web/src/app/profissionais/directory-avatar.tsx"),/\/api\/site-logo\//);
});
