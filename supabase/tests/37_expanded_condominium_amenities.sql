begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000371','condo-expanded-owner@example.test',now()),
('00000000-0000-4000-8000-000000000372','condo-expanded-reviewer@example.test',now()),
('00000000-0000-4000-8000-000000000373','condo-expanded-other@example.test',now());
insert into nucleo.platform_reviewers(user_id) values('00000000-0000-4000-8000-000000000372');
set local role authenticated;
select set_config('request.jwt.claim.aal','aal1',true);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000371',true);
do $$ declare org uuid; listing uuid; v uuid; data jsonb;
 d jsonb:='{"street":"Rua Segredo","street_number":"123","complement":"Apto 10","postal_code":"80000000","neighborhood":"Batel","city":"Curitiba","uf":"PR","description":"Apartamento ensolarado","bedrooms":2,"parking":1,"area_m2":75,"building_name":"Condomínio Reservado","condo_status":"yes","condo_amenities":["piscina","academia","marketplace / minimercado","sauna seca","simulador de golfe"],"condo_other":"Sala de degustação; churrasqueira comunitária"}';
begin
 perform public.nucleo_complete_registration('Owner Condo','company','Condo Agency');
 select id into org from nucleo.organizations;
 listing:=public.nucleo_panel_create_draft(org,'apartment','sale','Test condo',70000000);
 perform public.nucleo_save_listing_intake(listing,0,d);
 data:=public.nucleo_listing_intake(listing)->'details';
 if data->'condo_amenities' is distinct from '["piscina","academia","marketplace / minimercado","sauna seca","simulador de golfe"]'::jsonb or data->>'condo_other' is distinct from 'Sala de degustação; churrasqueira comunitária' or data->>'building_name' is distinct from 'Condomínio Reservado' then raise exception 'condo did not save: %',data;end if;
 begin perform public.nucleo_save_listing_intake(listing,1,jsonb_set(d,'{condo_amenities}','["injetado"]'));raise exception 'unknown amenity accepted';exception when check_violation then null;end;
 begin perform public.nucleo_save_listing_intake(listing,1,d-'building_name');raise exception 'missing name accepted';exception when invalid_parameter_value then null;end;
 begin perform public.nucleo_save_listing_intake(listing,1,jsonb_set(d,'{condo_status}','"no"'));raise exception 'standalone amenity accepted';exception when check_violation then null;end;
 begin perform public.nucleo_save_listing_intake(listing,1,jsonb_set(d,'{condo_other}','"owner@example.test"'));raise exception 'contact accepted';exception when check_violation then null;end;
 begin perform public.nucleo_save_listing_intake(listing,1,jsonb_set(d,'{condo_other}','"https://example.test"'));raise exception 'URL accepted';exception when check_violation then null;end;
 -- Legacy clients cannot wipe existing amenities by omitting the new fields.
 perform public.nucleo_save_listing_intake(listing,1,d-'condo_status'-'condo_amenities'-'condo_other');
 if public.nucleo_listing_intake(listing)->'details'->'condo_amenities' is distinct from '["piscina","academia","marketplace / minimercado","sauna seca","simulador de golfe"]'::jsonb or public.nucleo_listing_intake(listing)->'details'->>'condo_other' is distinct from 'Sala de degustação; churrasqueira comunitária' then raise exception 'legacy write lost amenities';end if;
 v:=public.nucleo_submit_verification(org,'12345-J','PR','12345678000190');
 insert into storage.objects(bucket_id,name) values('nucleo-draft-photos',listing::text||'/01');
 perform set_config('nucleo.test.condo_listing',listing::text,true);perform set_config('nucleo.test.condo_verification',v::text,true);
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000372',true);
select set_config('request.jwt.claim.aal','aal2',true);
select public.nucleo_review_verification(current_setting('nucleo.test.condo_verification')::uuid,'verified','Fixture source','Test only');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000371',true);
select set_config('request.jwt.claim.aal','aal1',true);
select public.nucleo_request_release(current_setting('nucleo.test.condo_listing')::uuid);
reset role;
select set_config('nucleo.test.condo_group',(select group_id::text from nucleo.public_eligible_offers where listing_id=current_setting('nucleo.test.condo_listing')::uuid),true);
set local role anon;
do $$ declare p jsonb; found_search jsonb; begin
 p:=public.nucleo_public_property(current_setting('nucleo.test.condo_group')::uuid,'sale');
 if p->'offers'->0->'condo_amenities' is distinct from '["piscina","academia","marketplace / minimercado","sauna seca","simulador de golfe"]'::jsonb or p->'offers'->0->>'condo_other' is distinct from 'Sala de degustação; churrasqueira comunitária' or p::text like '%Condomínio Reservado%' or p::text like '%Rua Segredo%' then raise exception 'public projection incorrect: %',p;end if;
 found_search:=public.nucleo_search_public(null,'sale',array['apartment'],array['Batel'],null,null,null,null,null,array['pool','gym','barbecue'],false,1);
 if not (found_search->'items'->0->'mentions' @> '["pool","gym","barbecue"]'::jsonb) then raise exception 'condo amenities not searchable: %',found_search;end if;
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000373',true);
do $$ begin
 begin perform public.nucleo_save_listing_intake(current_setting('nucleo.test.condo_listing')::uuid,2,'{}');raise exception 'foreign edit allowed';exception when insufficient_privilege then null;end;
end $$;
reset role;
rollback;
select 'PASS: expanded condominium catalogue, custom amenities, contact validation, public search and tenant isolation' as result;
