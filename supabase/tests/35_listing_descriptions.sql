begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000351','description-owner@example.test',now()),
('00000000-0000-4000-8000-000000000352','description-agent@example.test',now()),
('00000000-0000-4000-8000-000000000353','description-other@example.test',now());
insert into nucleo.organizations(id,public_name,kind,state,created_by) values
('10000000-0000-4000-8000-000000000351','Description Agency','company','active','00000000-0000-4000-8000-000000000351'),
('10000000-0000-4000-8000-000000000353','Other Description Agency','company','active','00000000-0000-4000-8000-000000000353');
insert into nucleo.organization_memberships(organization_id,user_id,role_key) values
('10000000-0000-4000-8000-000000000351','00000000-0000-4000-8000-000000000351','owner'),
('10000000-0000-4000-8000-000000000351','00000000-0000-4000-8000-000000000352','agent'),
('10000000-0000-4000-8000-000000000353','00000000-0000-4000-8000-000000000353','owner');
update nucleo.flow_engine_policy set enabled=true,monthly_included=1,monthly_attempt_limit=100;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000351',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$ declare org uuid:='10000000-0000-4000-8000-000000000351'; b jsonb; l uuid; begin
 if has_function_privilege(current_user,'public.nucleo_flow_description_reserve(uuid,uuid,uuid,text,text)','EXECUTE') then raise exception 'browser can reserve provider';end if;
 b:=public.nucleo_description_balance(org,null);
 if b is distinct from '{"total":20,"remaining":20}'::jsonb then raise exception 'initial allowance incorrect: %',b;end if;
 l:=public.nucleo_panel_create_draft(org,'apartment','sale','Test listing',10000000);
 perform set_config('nucleo.test_description_listing',l::text,true);
 if public.nucleo_description_balance(org,l) is distinct from b then raise exception 'draft does not share quota';end if;
 begin perform public.nucleo_description_balance('10000000-0000-4000-8000-000000000353',null);raise exception 'foreign balance allowed';exception when insufficient_privilege then null;end;
end $$;
reset role;
set local role service_role;
do $$ declare org uuid:='10000000-0000-4000-8000-000000000351'; actor uuid:='00000000-0000-4000-8000-000000000351'; r uuid; l uuid:=current_setting('nucleo.test_description_listing')::uuid; begin
 begin perform public.nucleo_flow_description_reserve(org,'00000000-0000-4000-8000-000000000353',null,'fixture','demo');raise exception 'external actor allowed';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_flow_description_reserve('10000000-0000-4000-8000-000000000353','00000000-0000-4000-8000-000000000353',l,'fixture','demo');raise exception 'foreign listing allowed';exception when insufficient_privilege then null;end;
 r:=public.nucleo_flow_description_reserve(org,actor,l,'fixture','demo');
 if r is null then raise exception 'reservation failed';end if;
 if public.nucleo_flow_description_reserve(org,actor,null,'fixture','demo') is not null then raise exception 'parallel request allowed';end if;
 if not public.nucleo_flow_engine_settle(r,'failed',1,1,2) then raise exception 'failure settlement';end if;
end $$;
reset role;
update nucleo.flow_engine_requests set started_at=clock_timestamp()-interval '20 seconds';
set local role authenticated;
do $$ begin
 if (public.nucleo_description_balance('10000000-0000-4000-8000-000000000351',null)->>'remaining')::int<>20 then raise exception 'failed attempt consumed allowance';end if;
end $$;
reset role;
set local role service_role;
do $$ declare org uuid:='10000000-0000-4000-8000-000000000351'; actor uuid:='00000000-0000-4000-8000-000000000351'; r uuid; begin
 r:=public.nucleo_flow_description_reserve(org,actor,null,'fixture','demo');
 if r is null or not public.nucleo_flow_engine_settle(r,'completed',10,5,15) then raise exception 'successful generation failed';end if;
end $$;
reset role;
update nucleo.flow_engine_requests set started_at=clock_timestamp()-interval '20 seconds';
set local role authenticated;
do $$ begin
 if (public.nucleo_description_balance('10000000-0000-4000-8000-000000000351',null)->>'remaining')::int<>19 then raise exception 'one generation did not consume one credit';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000352',true);
do $$ declare org uuid:='10000000-0000-4000-8000-000000000351'; begin
 if (public.nucleo_description_balance(org,null)->>'remaining')::int<>19 then raise exception 'agent does not share allowance';end if;
 begin perform public.nucleo_description_balance(org,current_setting('nucleo.test_description_listing')::uuid);raise exception 'agent gained edit access to owner listing';exception when insufficient_privilege then null;end;
end $$;
reset role;
set local role service_role;
do $$ declare r uuid; begin
 r:=public.nucleo_flow_engine_reserve('10000000-0000-4000-8000-000000000351','00000000-0000-4000-8000-000000000351',null,'sites','fixture','demo');
 if r is null or not public.nucleo_flow_engine_settle(r,'completed',1,1,2) then raise exception 'description consumed general credits';end if;
end $$;
reset role;
-- Fill remaining description allowance, without creating additional provider calls.
insert into nucleo.flow_engine_requests(organization_id,actor_id,feature,period,provider,model,status,started_at)
select '10000000-0000-4000-8000-000000000351','00000000-0000-4000-8000-000000000351','description',nucleo.flow_engine_period(),'fixture','demo','completed',clock_timestamp()-interval '20 seconds' from generate_series(1,19);
update nucleo.flow_engine_requests set started_at=clock_timestamp()-interval '20 seconds';
set local role service_role;
do $$ begin
 if public.nucleo_flow_description_reserve('10000000-0000-4000-8000-000000000351','00000000-0000-4000-8000-000000000351',null,'fixture','demo') is not null then raise exception 'description quota exceeded';end if;
 if public.nucleo_flow_description_reserve('10000000-0000-4000-8000-000000000353','00000000-0000-4000-8000-000000000353',null,'fixture','demo') is null then raise exception 'other organization quota affected';end if;
end $$;
reset role;
set local role anon;
do $$ begin
 if has_function_privilege(current_user,'public.nucleo_description_balance(uuid,uuid)','EXECUTE') then raise exception 'anonymous balance';end if;
 if has_function_privilege(current_user,'public.nucleo_flow_description_reserve(uuid,uuid,uuid,text,text)','EXECUTE') then raise exception 'anonymous provider access';end if;
end $$;
reset role;
rollback;
select 'PASS: description allowance, independent general credits, scope, failure, concurrency and settlement' as result;
