begin;
insert into auth.users(id,email,email_confirmed_at) values
 ('00000000-0000-4000-8000-000000000341','search-founder@example.test',now()),
 ('00000000-0000-4000-8000-000000000342','search-owner@example.test',now());
insert into nucleo.platform_owners(user_id) values('00000000-0000-4000-8000-000000000341');
insert into nucleo.organizations(id,public_name,kind,state,created_by) values('10000000-0000-4000-8000-000000000342','Search Agency','company','active','00000000-0000-4000-8000-000000000342');
insert into nucleo.organization_memberships(organization_id,user_id,role_key) values('10000000-0000-4000-8000-000000000342','00000000-0000-4000-8000-000000000342','owner');
set local role anon;
do $$ begin
 if has_function_privilege(current_user,'public.nucleo_flow_search_reserve(text,text,text)','EXECUTE') then raise exception 'anonymous provider reservation granted';end if;
 if has_function_privilege(current_user,'public.nucleo_control_search_policy(bigint,boolean,integer,integer,integer)','EXECUTE') then raise exception 'anonymous policy access';end if;
end $$;
reset role;
set local role service_role;
do $$ begin
 if public.nucleo_flow_search_reserve(repeat('a',64),'fixture','demo') is not null then raise exception 'default pause bypass';end if;
 begin perform public.nucleo_flow_search_reserve('raw IP','fixture','demo');raise exception 'raw identifier accepted';exception when invalid_parameter_value then null;end;
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000342',true);
select set_config('request.jwt.claim.aal','aal2',true);
do $$ begin
 begin perform public.nucleo_control_search_policy(1,true,3,2,2);raise exception 'tenant policy mutation';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000341',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$ begin
 begin perform public.nucleo_control_search_policy(1,true,3,2,2);raise exception 'founder MFA bypass';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.aal','aal2',true);
select public.nucleo_control_flow_policy(1,true,1,4);
select public.nucleo_control_search_policy(2,true,3,2,2);
reset role;
set local role service_role;
do $$ declare first_id uuid;second_id uuid;begin
 first_id:=public.nucleo_flow_search_reserve(repeat('a',64),'fixture','demo');
 if first_id is null then raise exception 'public reservation failed';end if;
 if public.nucleo_flow_search_reserve(repeat('a',64),'fixture','demo') is not null then raise exception 'concurrent request allowed';end if;
 if not public.nucleo_flow_engine_settle(first_id,'completed',100,20,22) then raise exception 'settlement failed';end if;
 second_id:=public.nucleo_flow_search_reserve(repeat('a',64),'fixture','demo');
 if second_id is null then raise exception 'second request failed';end if;
 if not public.nucleo_flow_engine_settle(second_id,'failed',10,3,5) then raise exception 'failed attempt missing';end if;
 if public.nucleo_flow_search_reserve(repeat('a',64),'fixture','demo') is not null then raise exception 'hourly or daily quota bypass';end if;
end $$;
reset role;
update nucleo.flow_engine_requests set started_at=clock_timestamp()-interval '2 hours' where feature='search';
set local role service_role;
do $$ declare other_id uuid;professional_id uuid;begin
 if public.nucleo_flow_search_reserve(repeat('a',64),'fixture','demo') is not null then raise exception 'daily quota bypass';end if;
 other_id:=public.nucleo_flow_search_reserve(repeat('b',64),'fixture','demo');
 if other_id is null then raise exception 'unrelated visitor blocked';end if;
 perform public.nucleo_flow_engine_settle(other_id,'completed',100,20,22);
 if public.nucleo_flow_search_reserve(repeat('c',64),'fixture','demo') is not null then raise exception 'public monthly cap bypass';end if;
 professional_id:=public.nucleo_flow_engine_reserve('10000000-0000-4000-8000-000000000342','00000000-0000-4000-8000-000000000342',null,'sites','fixture','demo');
 if professional_id is null then raise exception 'public search consumed agency allowance';end if;
 perform public.nucleo_flow_engine_settle(professional_id,'completed',1000,200,50);
end $$;
reset role;
set local role authenticated;
select public.nucleo_control_search_policy(3,true,20,6,15);
reset role;
set local role service_role;
do $$ begin
 if public.nucleo_flow_search_reserve(repeat('d',64),'fixture','demo') is not null then raise exception 'global cap bypass';end if;
end $$;
reset role;
set local role authenticated;
do $$ declare u jsonb;begin
 u:=public.nucleo_control_flow_usage();
 if (u->>'attempts')::int is distinct from 4 or (u->'public_search'->>'attempts')::int is distinct from 3 or (u->'public_search'->>'completed')::int is distinct from 2 then raise exception 'public search accounting wrong: %',u;end if;
end $$;
reset role;
rollback;
select 'PASS: public Flow reservations, visitor throttles, MFA, monthly/global caps and separate agency quota' as result;
