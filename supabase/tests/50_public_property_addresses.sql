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

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000291',true);
do $$begin
 perform public.nucleo_save_listing_map(current_setting('nucleo.test.catalog_a')::uuid,1,-25.44321,-49.28765);
 if public.nucleo_listing_map(current_setting('nucleo.test.catalog_a')::uuid)->>'latitude'<>'-25.44' then raise exception 'approximation failed';end if;
 begin perform public.nucleo_save_listing_map(current_setting('nucleo.test.catalog_b')::uuid,1,-25.4,-49.2);raise exception 'cross tenant write';exception when insufficient_privilege then null;end;
end$$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000292',true);
select public.nucleo_save_listing_map(current_setting('nucleo.test.catalog_b')::uuid,1,-25.44321,-49.28765);
select public.nucleo_save_listing_map(current_setting('nucleo.test.catalog_c')::uuid,1,-25.44321,-49.28765);
reset role;
set local role anon;
do $$declare r jsonb;begin
 r:=public.nucleo_map_search('sale',array['apartment'],array['Água Verde'],2,null,null,null,80000000,array[]::text[],false,-26,-50,-25,-49);
 if (r->>'total')::int is distinct from 1 then raise exception 'duplicate or draft exposed: %',r;end if;
 if (r->'items'->0->>'price_cents')::bigint is distinct from 69000000 or r::text like '%Rua Segredo%' or r::text like '%25.44321%' then raise exception 'public map exposes invalid data';end if;
 r:=public.nucleo_map_search('sale',array['apartment'],array['Água Verde'],3,null,null,null,null,array[]::text[],false,-26,-50,-25,-49);
 if (r->>'total')::int is distinct from 0 then raise exception 'filter or draft ignored';end if;
 r:=public.nucleo_map_search('sale',array[]::text[],array[]::text[],null,null,null,null,null,array[]::text[],false,-24,-50,-23,-49);
 if (r->>'total')::int is distinct from 0 then raise exception 'bounds ignored';end if;
 begin perform public.nucleo_save_listing_map(current_setting('nucleo.test.catalog_a')::uuid,1,-25.4,-49.2);raise exception 'anon write';exception when insufficient_privilege then null;end;
end$$;
reset role;
update nucleo.listing_details set street='New address' where listing_id=current_setting('nucleo.test.catalog_a')::uuid;
do $$begin
 if exists(select 1 from nucleo.listing_map_locations where listing_id=current_setting('nucleo.test.catalog_a')::uuid) then raise exception 'obsolete map position retained';end if;
end$$;
set local role anon;
do $$declare r jsonb; group_id uuid;begin
 -- The public group returned by the existing catalog identifies the published offer.
 r:=public.nucleo_search_public(null,'sale',array['apartment'],array['Água Verde'],null,null,null,null,null,array[]::text[],false,1);
 group_id:=(r->'items'->0->>'id')::uuid;
 r:=public.nucleo_public_addresses(jsonb_build_array(jsonb_build_object('group_id',group_id,'purpose','sale','advertiser_id',current_setting('nucleo.test.site_b'))));
 if jsonb_array_length(r)<>1 or r->0->>'street' is distinct from 'Rua Segredo' or r->0->>'street_number' is distinct from '123' or r::text like '%Apto 10%' then raise exception 'public address projection invalid: %',r;end if;
 r:=public.nucleo_public_addresses(jsonb_build_array(jsonb_build_object('group_id',current_setting('nucleo.test.catalog_c'),'purpose','sale')));
 if jsonb_array_length(r)<>0 then raise exception 'draft address exposed';end if;
end$$;
reset role;
rollback;
select 'PASS: published address projection, draft isolation and private unit exclusion' as result;
