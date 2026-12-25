begin;
insert into auth.users(id,email) values
 ('00000000-0000-4000-8000-000000000061','owner-a@example.test'),
 ('00000000-0000-4000-8000-000000000062','owner-b@example.test');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000061',true);
do $$
declare org uuid; listing uuid; payload jsonb:='{"street":"Rua Teste","street_number":"123","neighborhood":"Bairro Teste","city":"Curitiba","uf":"PR","area_m2":70,"bedrooms":2,"suites":1}';
begin
 perform public.nucleo_complete_registration('Owner A','company','Agency A');
 select id into org from nucleo.organizations;
 listing:=public.nucleo_panel_create_draft(org,'apartment','sale','Test private details',100000);
 if public.nucleo_save_listing_intake(listing,0,payload)<>1 then raise exception 'initial revision wrong';end if;
 if public.nucleo_listing_intake(listing)->'details'->>'street'<>'Rua Teste' then raise exception 'private data missing';end if;
 begin
  perform public.nucleo_save_listing_intake(listing,0,payload);raise exception 'stale write allowed';
 exception when invalid_parameter_value then null;end;
 insert into storage.objects(bucket_id,name) values('nucleo-draft-photos',listing::text||'/01');
 insert into storage.objects(bucket_id,name) values('nucleo-draft-photos',listing::text||'/25');
 if (select count(*) from storage.objects where bucket_id='nucleo-draft-photos')<>2 then raise exception 'private photo not readable';end if;
 begin
  insert into storage.objects(bucket_id,name) values('nucleo-draft-photos',listing::text||'/26');raise exception 'invalid photo slot accepted';
 exception when insufficient_privilege then null;end;
 perform set_config('nucleo.test.details_listing',listing::text,true);
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000062',true);
do $$
declare listing uuid:=current_setting('nucleo.test.details_listing')::uuid;
begin
 perform public.nucleo_complete_registration('Owner B','company','Agency B');
 if (select count(*) from storage.objects where bucket_id='nucleo-draft-photos')<>0 then raise exception 'competitor photo leaked';end if;
 begin
  perform public.nucleo_listing_intake(listing);raise exception 'competitor details leaked';
 exception when insufficient_privilege then null;end;
 begin
  perform public.nucleo_save_listing_intake(listing,1,'{}');raise exception 'competitor update allowed';
 exception when insufficient_privilege then null;end;
 begin
  insert into storage.objects(bucket_id,name) values('nucleo-draft-photos',listing::text||'/02');raise exception 'competitor photo inserted';
 exception when insufficient_privilege then null;end;
end $$;
reset role;
set local role anon;
do $$ begin
 if (select count(*) from storage.objects where bucket_id='nucleo-draft-photos')<>0 or has_function_privilege(current_user,'public.nucleo_listing_intake(uuid)','EXECUTE') then raise exception 'anonymous private details leaked';end if;
end $$;
reset role;
rollback;
select 'PASS: intake revision, private storage policy, slot bounds and cross-tenant/anonymous denial' as result;
