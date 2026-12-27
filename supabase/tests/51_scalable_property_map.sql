begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000291','map-a@example.test',now()),
('00000000-0000-4000-8000-000000000292','map-b@example.test',now()),
('00000000-0000-4000-8000-000000000293','map-reviewer@example.test',now());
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

reset role;
-- Draft address deliberately different; no job for a draft.
update nucleo.listing_details set street='Rua Apenas Rascunho' where listing_id=current_setting('nucleo.test.catalog_c')::uuid;
set local role service_role;
do $$declare jobs jsonb; v_key text; v_lease uuid;begin
 jobs:=public.nucleo_map_geocode_claim(5,1);
 if jsonb_array_length(jobs)<>1 or jobs->0->>'street' is distinct from 'Rua Segredo' or jobs::text like '%Apto 10%' then raise exception 'geocode claim incorrect: %',jobs;end if;
 v_key:=jobs->0->>'address_key';v_lease:=(jobs->0->>'lease_token')::uuid;
 if public.nucleo_map_geocode_finish(v_key,gen_random_uuid(),'resolved',-25.44321,-49.28765,false) then raise exception 'invalid lease accepted';end if;
 if not public.nucleo_map_geocode_finish(v_key,v_lease,'resolved',-25.44321,-49.28765,false) then raise exception 'valid lease denied';end if;
 if jsonb_array_length(public.nucleo_map_geocode_claim(5,1))<>0 then raise exception 'daily budget exceeded';end if;
 if jsonb_array_length(public.nucleo_map_geocode_claim(5,100))<>0 then raise exception 'already located address or draft queued';end if;
end$$;
reset role;
set local role anon;
do $$declare r jsonb;begin
 r:=public.nucleo_map_viewport('sale',array['apartment'],array['Água Verde'],2,null,null,null,80000000,array[]::text[],false,-26,-50,-25,-49,1);
 if (r->>'total')::int is distinct from 1 or (r->'clusters'->0->>'count')::int is distinct from 1 or (r->'items'->0->>'price_cents')::bigint is distinct from 69000000 then raise exception 'viewport grouping or price incorrect: %',r;end if;
 if r->'items'->0->'address'->>'street' is distinct from 'Rua Segredo' or r::text like '%Apto 10%' then raise exception 'viewport address or privacy incorrect';end if;
 r:=public.nucleo_map_viewport('sale',array[]::text[],array[]::text[],null,null,null,null,null,array[]::text[],false,-24,-50,-23,-49,1);
 if (r->>'total')::int is distinct from 0 then raise exception 'viewport bounds ignored';end if;
 begin perform public.nucleo_map_geocode_claim(5,1000);raise exception 'public geocode lease';exception when insufficient_privilege then null;end;
end$$;
reset role;
rollback;
select 'PASS: geocode queue, address deduplication, lease, daily budget, viewport, prices and public isolation' as result;
