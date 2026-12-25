begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000101','owner-a@example.test',now()),
('00000000-0000-4000-8000-000000000102','owner-b@example.test',now()),
('00000000-0000-4000-8000-000000000103','reviewer@example.test',now());
insert into nucleo.platform_reviewers(user_id) values('00000000-0000-4000-8000-000000000103');
set local role authenticated;
select set_config('request.jwt.claim.aal','aal1',true);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000101',true);
do $$
declare org uuid; a uuid; v uuid;
begin
 perform public.nucleo_complete_registration('Owner A','company','Agency A');
 select id into org from nucleo.organizations;
 a:=public.nucleo_panel_create_draft(org,'apartment','sale','Private title A',70000000);
 perform public.nucleo_save_listing_intake(a,0,'{"street":"Rua Segredo","street_number":"123","complement":"Apto 10","postal_code":"80000000","neighborhood":"Água Verde","city":"Curitiba","uf":"PR","description":"Apartamento ensolarado","bedrooms":2,"parking":1,"area_m2":75}');
 v:=public.nucleo_submit_verification(org,'12345-J','PR','12345678000190');
 insert into storage.objects(bucket_id,name) values('nucleo-draft-photos',a::text||'/01');
 perform set_config('nucleo.test.catalog_a',a::text,true);perform set_config('nucleo.test.catalog_v_a',v::text,true);
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000102',true);
do $$
declare org uuid; b uuid; c uuid; v uuid;
begin
 perform public.nucleo_complete_registration('Owner B','company','Agency B');
 select id into org from nucleo.organizations;
 b:=public.nucleo_panel_create_draft(org,'apartment','sale','Private title B',69000000);
 c:=public.nucleo_panel_create_draft(org,'apartment','sale','Different unit',71000000);
 perform public.nucleo_save_listing_intake(b,0,'{"street":"Rua Segredo","street_number":"123","complement":"Apto 10","postal_code":"80000000","neighborhood":"Água Verde","city":"Curitiba","uf":"PR","bedrooms":2,"parking":1,"area_m2":75}');
 perform public.nucleo_save_listing_intake(c,0,'{"street":"Rua Segredo","street_number":"123","complement":"Apto 11","postal_code":"80000000","neighborhood":"Água Verde","city":"Curitiba","uf":"PR","bedrooms":3}');
 v:=public.nucleo_submit_verification(org,'67890-J','PR','98765432000112');
 insert into storage.objects(bucket_id,name) values('nucleo-draft-photos',c::text||'/01');
 perform set_config('nucleo.test.catalog_b',b::text,true);perform set_config('nucleo.test.catalog_c',c::text,true);perform set_config('nucleo.test.catalog_v_b',v::text,true);
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000103',true);
select set_config('request.jwt.claim.aal','aal2',true);
select public.nucleo_review_verification(current_setting('nucleo.test.catalog_v_a')::uuid,'verified','Fixture source','Test only');
select public.nucleo_review_verification(current_setting('nucleo.test.catalog_v_b')::uuid,'verified','Fixture source','Test only');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000101',true);
select set_config('request.jwt.claim.aal','aal1',true);
select public.nucleo_request_release(current_setting('nucleo.test.catalog_a')::uuid);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000102',true);
select public.nucleo_request_release(current_setting('nucleo.test.catalog_b')::uuid);
-- C is still a private draft; not visible despite credential verified.
reset role;
set local role anon;
do $$
declare data jsonb; item jsonb; detail jsonb;
begin
 data:=public.nucleo_public_catalog('sale',null,'Agua Verde');
 if (data->>'total')::integer<>1 then raise exception 'grouping or accent filter failed';end if;
 item:=data->'items'->0;
 if (item->>'advertiser_count')::int<>2 or (item->>'price_cents')::bigint<>69000000 then raise exception 'impartial offer aggregation failed';end if;
 detail:=public.nucleo_public_property((item->>'id')::uuid,'sale');
 if item->>'cover_photo' is null or detail::text not like '%'||(item->>'cover_photo')||'%' then raise exception 'published photo absent';end if;
 perform set_config('nucleo.test.public_photo',item->>'cover_photo',true);
 if has_function_privilege(current_user,'public.nucleo_public_photo_path(uuid)','EXECUTE') or (select count(*) from storage.objects)>0 then raise exception 'private storage path exposed';end if;
 if detail::text not like '%Apartamento ensolarado%' then raise exception 'published description missing';end if;
 if jsonb_array_length(detail->'offers')<>2 then raise exception 'all advertisers not visible';end if;
 if detail::text like '%Rua Segredo%' or detail::text like '%12345678000190%' then raise exception 'private fields leaked';end if;
 begin perform 1 from nucleo.public_eligible_offers;raise exception 'private view exposed';exception when insufficient_privilege then null;end;
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000102',true);
select public.nucleo_request_release(current_setting('nucleo.test.catalog_c')::uuid);
reset role;
set local role anon;
do $$ begin
 if (public.nucleo_public_catalog()->>'total')::int<>2 then raise exception 'different units incorrectly grouped';end if;
 if (public.nucleo_public_catalog('sale',null,null,3)->>'total')::int<>1 then raise exception 'bedroom filter failed';end if;
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000103',true);
select set_config('request.jwt.claim.aal','aal2',true);
do $$ begin
 if jsonb_array_length(public.nucleo_control_flagged_offers())<>2 then raise exception 'published duplicate offers not available for post-publication review';end if;
end $$;
select public.nucleo_review_verification(current_setting('nucleo.test.catalog_v_b')::uuid,'revoked','Fixture source','Test revocation');
reset role;
set local role anon;
do $$ begin
 if (public.nucleo_public_catalog()->>'total')::int<>1 or (public.nucleo_public_catalog()->'items'->0->>'advertiser_count')::int<>1 then raise exception 'revoked offers still visible';end if;
end $$;
reset role;
set local role service_role;
do $$ begin
 if public.nucleo_public_photo_path(current_setting('nucleo.test.public_photo')::uuid) is distinct from current_setting('nucleo.test.catalog_a')||'/01' then raise exception 'eligible media not resolved';end if;
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000101',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$ begin
 begin perform public.nucleo_control_moderate_listing(current_setting('nucleo.test.catalog_a')::uuid,'Unauthorized');raise exception 'ordinary user moderated';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000103',true);
select set_config('request.jwt.claim.aal','aal2',true);
select public.nucleo_control_moderate_listing(current_setting('nucleo.test.catalog_a')::uuid,'Fixture post-publication moderation');
reset role;
set local role service_role;
do $$ begin
 if public.nucleo_public_photo_path(current_setting('nucleo.test.public_photo')::uuid) is not null then raise exception 'moderated photo still available';end if;
end $$;
reset role;
set local role anon;
do $$ begin
 if (public.nucleo_public_catalog()->>'total')::int<>0 then raise exception 'moderated offer visible';end if;
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000101',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$ begin
 if public.nucleo_release_status(current_setting('nucleo.test.catalog_a')::uuid)->>'state'<>'moderated' then raise exception 'moderation not reported to advertiser';end if;
 begin perform public.nucleo_request_release(current_setting('nucleo.test.catalog_a')::uuid);raise exception 'moderation bypass';exception when insufficient_privilege then null;end;
end $$;
reset role;
rollback;
select 'PASS: live release projection, grouping, distinct units, private fields, filters and credential revocation' as result;
