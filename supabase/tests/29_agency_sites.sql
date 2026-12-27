begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000291','site-a@example.test',now()),
('00000000-0000-4000-8000-000000000292','site-b@example.test',now()),
('00000000-0000-4000-8000-000000000293','site-reviewer@example.test',now());
insert into nucleo.platform_reviewers(user_id) values('00000000-0000-4000-8000-000000000293');
set local role authenticated;
select set_config('request.jwt.claim.aal','aal1',true);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000291',true);
do $$
declare org uuid; a uuid; v uuid;
begin
 perform public.nucleo_complete_registration('Owner A','company','Agency A');
 select id into org from nucleo.organizations;
 perform set_config('nucleo.test.site_a',org::text,true);
 a:=public.nucleo_panel_create_draft(org,'apartment','sale','Private title A',70000000);
 perform public.nucleo_save_listing_intake(a,0,'{"street":"Rua Segredo","street_number":"123","complement":"Apto 10","postal_code":"80000000","neighborhood":"Água Verde","city":"Curitiba","uf":"PR","description":"Apartamento ensolarado","bedrooms":2,"parking":1,"area_m2":75}');
 v:=public.nucleo_submit_verification(org,'12345-J','PR','12345678000190');
 insert into storage.objects(bucket_id,name) values('nucleo-draft-photos',a::text||'/01');
 perform set_config('nucleo.test.catalog_a',a::text,true);perform set_config('nucleo.test.catalog_v_a',v::text,true);
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000292',true);
do $$
declare org uuid; b uuid; c uuid; v uuid;
begin
 perform public.nucleo_complete_registration('Owner B','company','Agency B');
 select id into org from nucleo.organizations;
 perform set_config('nucleo.test.site_b',org::text,true);
 b:=public.nucleo_panel_create_draft(org,'apartment','sale','Private title B',69000000);
 c:=public.nucleo_panel_create_draft(org,'apartment','sale','Different unit',71000000);
 perform public.nucleo_save_listing_intake(b,0,'{"street":"Rua Segredo","street_number":"123","complement":"Apto 10","postal_code":"80000000","neighborhood":"Água Verde","city":"Curitiba","uf":"PR","bedrooms":2,"parking":1,"area_m2":75}');
 perform public.nucleo_save_listing_intake(c,0,'{"street":"Rua Segredo","street_number":"123","complement":"Apto 11","postal_code":"80000000","neighborhood":"Água Verde","city":"Curitiba","uf":"PR","bedrooms":3}');
 v:=public.nucleo_submit_verification(org,'67890-J','PR','98765432000112');
 insert into storage.objects(bucket_id,name) values('nucleo-draft-photos',c::text||'/01');
 perform set_config('nucleo.test.catalog_b',b::text,true);perform set_config('nucleo.test.catalog_c',c::text,true);perform set_config('nucleo.test.catalog_v_b',v::text,true);
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000293',true);
select set_config('request.jwt.claim.aal','aal2',true);
select public.nucleo_review_verification(current_setting('nucleo.test.catalog_v_a')::uuid,'verified','Fixture source','Test only');
select public.nucleo_review_verification(current_setting('nucleo.test.catalog_v_b')::uuid,'verified','Fixture source','Test only');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000291',true);
select set_config('request.jwt.claim.aal','aal1',true);
select public.nucleo_request_release(current_setting('nucleo.test.catalog_a')::uuid);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000292',true);
select public.nucleo_request_release(current_setting('nucleo.test.catalog_b')::uuid);

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000291',true);
do $$
declare org uuid:=current_setting('nucleo.test.site_a')::uuid; other_org uuid:=current_setting('nucleo.test.site_b')::uuid;
 cfg jsonb:='{"slug":"site-a","model":"signature","brand":"Agency A","title":"Find your home","subtitle":"Explore our properties","accent":""}';
begin
 if (public.nucleo_site_snapshot(org)->>'revision')::int<>0 then raise exception 'unexpected initial site';end if;
 perform public.nucleo_site_save(org,0,cfg,false);
 if public.nucleo_site_public('site-a') is not null then raise exception 'draft exposed';end if;
 perform public.nucleo_site_save(org,1,cfg,true);
 perform public.nucleo_site_save(org,2,jsonb_set(cfg,'{title}','"Private draft title"'),false);
 if public.nucleo_site_public('site-a')->'config'->>'title'<>'Find your home' then raise exception 'draft changed live version';end if;
 begin perform public.nucleo_site_save(org,1,cfg,false);raise exception 'stale write accepted';exception when serialization_failure then null;end;
 begin perform public.nucleo_site_snapshot(other_org);raise exception 'foreign configuration accessible';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_site_save(other_org,0,cfg,true);raise exception 'foreign publication allowed';exception when insufficient_privilege then null;end;
 if not public.nucleo_site_claim_ai(org) then raise exception 'AI first claim denied';end if;
 if public.nucleo_site_claim_ai(org) then raise exception 'AI rate limit not enforced';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000292',true);
do $$
declare org uuid:=current_setting('nucleo.test.site_b')::uuid; cfg jsonb:='{"slug":"site-a","model":"urban","brand":"Agency B","title":"Find your home","subtitle":"Explore our properties","accent":""}';
begin
 begin perform public.nucleo_site_save(org,0,cfg,true);raise exception 'duplicate slug accepted';exception when unique_violation then null;end;
 perform public.nucleo_site_save(org,0,jsonb_set(cfg,'{slug}','"site-b"'),true);
end $$;
reset role;
set local role anon;
do $$ declare a jsonb;b jsonb;begin
 a:=public.nucleo_site_public_catalog('site-a','{}',1);
 b:=public.nucleo_site_public_catalog('site-b','{}',1);
 if (a->>'total')::int is distinct from 1 or (b->>'total')::int is distinct from 1 then raise exception 'inventory isolation failed: %, %',a,b;end if;
 if (a->'items'->0->>'price_cents')::bigint is distinct from 70000000 or (b->'items'->0->>'price_cents')::bigint is distinct from 69000000 then raise exception 'advertiser price mixed';end if;
 if a::text like '%Rua Segredo%' or b::text like '%Different unit%' or a::text like '%Private title B%' then raise exception 'private or foreign inventory exposed';end if;
 if has_function_privilege(current_user,'public.nucleo_site_save(uuid,bigint,jsonb,boolean)','EXECUTE') then raise exception 'anonymous write granted';end if;
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000291',true);
-- The trusted processor creates immutable private cover bytes. A draft cover
-- is not public until the site revision is published explicitly.
reset role;
insert into storage.objects(bucket_id,name) values('nucleo-site-covers',current_setting('nucleo.test.site_a')||'/00000000-0000-4000-8000-000000000299.webp');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000291',true);
do $$ declare org uuid:=current_setting('nucleo.test.site_a')::uuid;cover uuid:='00000000-0000-4000-8000-000000000299';
begin
 perform public.nucleo_site_cover_set(org,3,cover);
 if public.nucleo_site_preview(org)->>'cover_id' is distinct from cover::text or public.nucleo_site_public('site-a')->>'cover_id' is not null then raise exception 'draft cover isolation failed';end if;
 perform public.nucleo_site_save(org,4,public.nucleo_site_snapshot(org)->'draft',true);
 if public.nucleo_site_public('site-a')->>'cover_id' is distinct from cover::text then raise exception 'cover not published';end if;
 perform public.nucleo_site_cover_set(org,5,null);
 if public.nucleo_site_preview(org)->>'cover_id' is not null or public.nucleo_site_public('site-a')->>'cover_id' is distinct from cover::text then raise exception 'draft restoration changed public cover';end if;
end $$;
-- Domain verification is independent of site configuration; only the server
-- service role may finalize a DNS challenge. Competing pending claims cannot
-- block ownership verification.
do $$
declare org uuid:=current_setting('nucleo.test.site_a')::uuid; d jsonb;
begin
 d:=public.nucleo_site_domain_connect(org,'site-a.example.com');
 perform set_config('nucleo.test.domain_token',d->>'challenge',true);
 if public.nucleo_site_domain_resolve('site-a.example.com') is not null then raise exception 'unverified host routes';end if;
 if public.nucleo_site_domain_claim_check(org) is null then raise exception 'first domain check denied';end if;
 if public.nucleo_site_domain_claim_check(org) is not null then raise exception 'domain rate limit failed';end if;
 if has_function_privilege(current_user,'public.nucleo_site_domain_verified(uuid,uuid,text,uuid)','EXECUTE') then raise exception 'browser can forge DNS proof';end if;
 begin perform public.nucleo_site_domain_connect(current_setting('nucleo.test.site_b')::uuid,'site-b.example.com');raise exception 'changed another agency domain';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000292',true);
do $$ declare d jsonb; begin
 d:=public.nucleo_site_domain_connect(current_setting('nucleo.test.site_b')::uuid,'site-a.example.com');
 perform set_config('nucleo.test.domain_token_b',d->>'challenge',true);
 if d->>'challenge' is not distinct from current_setting('nucleo.test.domain_token') then raise exception 'challenge not unique';end if;
 perform public.nucleo_site_domain_claim_check(current_setting('nucleo.test.site_b')::uuid);
end $$;
reset role;
set local role service_role;
do $$ begin
 if public.nucleo_site_domain_verified(current_setting('nucleo.test.site_a')::uuid,'00000000-0000-4000-8000-000000000291','site-a.example.com','00000000-0000-4000-8000-000000000001') then raise exception 'wrong token accepted';end if;
 if not public.nucleo_site_domain_verified(current_setting('nucleo.test.site_a')::uuid,'00000000-0000-4000-8000-000000000291','site-a.example.com',current_setting('nucleo.test.domain_token')::uuid) then raise exception 'valid claim denied';end if;
 begin
  perform public.nucleo_site_domain_verified(current_setting('nucleo.test.site_b')::uuid,'00000000-0000-4000-8000-000000000292','site-a.example.com',current_setting('nucleo.test.domain_token_b')::uuid);
  raise exception 'duplicate verified domain accepted';
 exception when unique_violation then null;end;
end $$;
reset role;
set local role anon;
do $$ begin
 if public.nucleo_site_domain_resolve('site-a.example.com')->>'slug' is distinct from 'site-a' then raise exception 'verified domain not routed to rightful organization';end if;
 if has_function_privilege(current_user,'public.nucleo_site_domain_connect(uuid,text)','EXECUTE') then raise exception 'anonymous domain change allowed';end if;
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000291',true);
select public.nucleo_site_unpublish(current_setting('nucleo.test.site_a')::uuid,6);
do $$ begin
 if public.nucleo_site_public('site-a') is not null or public.nucleo_site_domain_resolve('site-a.example.com') is not null then raise exception 'unpublished site still visible';end if;
 if public.nucleo_site_snapshot(current_setting('nucleo.test.site_a')::uuid)->>'reserved_slug' is distinct from 'site-a' then raise exception 'address reservation lost';end if;
end $$;
reset role;
rollback;
select 'PASS: agency site revision, publication, public inventory isolation, slug reservation, DNS ownership and permissions' as result;
