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
do $$ declare a jsonb;b jsonb;all_rows jsonb;refs jsonb;comp jsonb;begin
 a:=public.nucleo_search_public('site-a','sale',array['apartment'],array['Água Verde'],null,null,null,null,80000000,array[]::text[],false,1);
 b:=public.nucleo_search_public('site-b','sale',array['apartment'],array['Água Verde'],null,null,null,null,80000000,array[]::text[],false,1);
 if (a->>'total')::int is distinct from 1 or (b->>'total')::int is distinct from 1 then raise exception 'site isolation failed';end if;
 if (a->'items'->0->>'price_cents')::bigint is distinct from 70000000 or (b->'items'->0->>'price_cents')::bigint is distinct from 69000000 then raise exception 'wrong scoped offer';end if;
 all_rows:=public.nucleo_search_public(null,'sale',array['apartment'],array['Água Verde','Batel'],null,null,null,null,80000000,array[]::text[],false,1);
 if (all_rows->>'total')::int is distinct from 1 then raise exception 'duplicates not grouped or private listing exposed: %',all_rows;end if;
 if all_rows::text like '%Rua Segredo%' or all_rows::text like '%Different unit%' then raise exception 'private data exposed';end if;
 refs:=jsonb_build_array(jsonb_build_object('id',a->'items'->0->>'id','purpose','sale'));
 comp:=public.nucleo_compare_public('site-a',refs);
 if (comp->0->>'price_cents')::bigint is distinct from 70000000 then raise exception 'comparison wrong advertiser';end if;
 comp:=public.nucleo_compare_public(null,refs);
 if (comp->0->>'price_cents')::bigint is distinct from 69000000 then raise exception 'comparison wrong portal offer';end if;
 if public.nucleo_compare_public('site-b',jsonb_build_array(jsonb_build_object('id','00000000-0000-4000-8000-000000000999','purpose','sale')))<>'[]'::jsonb then raise exception 'nonpublic result';end if;
 if (public.nucleo_search_public(null,'sale',array[]::text[],array['Inexistente'],null,null,null,null,null,array[]::text[],false,1)->>'total')::int is distinct from 0 then raise exception 'location ignored';end if;
 if (public.nucleo_search_public(null,'sale',array[]::text[],array[]::text[],null,null,null,null,null,array[]::text[],true,1)->>'total')::int is distinct from 0 then raise exception 'empty intent ignored';end if;
 -- A direct anonymous call must fail at the schema or execution boundary.
 begin
  perform nucleo.search_catalog_scoped(null,'all',array[]::text[],array[]::text[],null,null,null,null,null,array[]::text[],false,1);
  raise exception 'private helper exposed';
 exception when insufficient_privilege then null;
 end;
 if has_function_privilege(current_user,'public.nucleo_search_preview(uuid,text,text[],text[],integer,integer,integer,integer,bigint,text[],boolean,integer)','EXECUTE') then raise exception 'anonymous preview';end if;
end $$;
reset role;
do $$ begin
 if has_schema_privilege('anon','nucleo','USAGE') then raise exception 'private schema usage granted';end if;
 if has_function_privilege('anon','nucleo.search_catalog_scoped(uuid,text,text[],text[],integer,integer,integer,integer,bigint,text[],boolean,integer)','EXECUTE') then raise exception 'private helper execute granted';end if;
end $$;
rollback;
select 'PASS: structured search, public grouping, site scope, comparison and private isolation' as result;
