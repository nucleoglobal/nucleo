begin;
insert into auth.users(id,email) values ('00000000-0000-4000-8000-000000000071','complete-a@example.test'),('00000000-0000-4000-8000-000000000072','complete-b@example.test');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000071',true);
do $$
declare org uuid; listing uuid; initial_count bigint; payload jsonb:='{"street":"Rua Teste","street_number":"12","neighborhood":"Centro","city":"Curitiba","uf":"PR","postal_code":"80000000","area_m2":70,"total_area_m2":95,"building_name":"Edifício Teste","floor":3,"furnishing":"partial","condition":"good","occupancy":"vacant"}';
begin
 perform public.nucleo_complete_registration('Complete A','company','Agency Complete A');
 select id into org from nucleo.organizations;
 listing:=public.nucleo_create_complete_intake(org,'apartment','sale','Complete ficha',100000,payload);
 if public.nucleo_listing_intake(listing)->'details'->>'building_name'<>'Edifício Teste' then raise exception 'missing extended fields';end if;
 if public.nucleo_listing_intake(listing)->'details'->>'floor'<>'3' then raise exception 'missing floor';end if;
 select count(*) into initial_count from nucleo.listings;
 begin
  perform public.nucleo_create_complete_intake(org,'apartment','sale','Invalid ficha',100000,payload||'{"floor":301}');
  raise exception 'invalid field accepted';
 exception when check_violation then null;end;
 if (select count(*) from nucleo.listings)<>initial_count then raise exception 'invalid create was not atomic';end if;
 if public.nucleo_save_listing_intake(listing,1,payload||'{"floor":4}')<>2 then raise exception 'update revision incorrect';end if;
 if public.nucleo_listing_intake(listing)->'details'->>'floor'<>'4' then raise exception 'update lost';end if;
 perform set_config('nucleo.test.complete_org',org::text,true);
 perform set_config('nucleo.test.complete_listing',listing::text,true);
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000072',true);
do $$
begin
 perform public.nucleo_complete_registration('Complete B','company','Agency Complete B');
 begin
  perform public.nucleo_create_complete_intake(current_setting('nucleo.test.complete_org')::uuid,'apartment','sale','Unauthorized',100000,null);
  raise exception 'cross-tenant creation allowed';
 exception when insufficient_privilege then null;end;
 begin
  perform public.nucleo_listing_intake(current_setting('nucleo.test.complete_listing')::uuid);
  raise exception 'cross-tenant read allowed';
 exception when insufficient_privilege then null;end;
end $$;
reset role;
set local role anon;
do $$ begin
 if has_function_privilege(current_user,'public.nucleo_create_complete_intake(uuid,text,text,text,bigint,jsonb)','EXECUTE') then raise exception 'anonymous creation allowed';end if;
end $$;
reset role;
rollback;
select 'PASS: complete atomic intake, extended validation, revision and tenant isolation' as result;
