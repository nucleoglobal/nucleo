begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000321','engine-owner@example.test',now()),
('00000000-0000-4000-8000-000000000322','engine-agent@example.test',now()),
('00000000-0000-4000-8000-000000000323','engine-founder@example.test',now()),
('00000000-0000-4000-8000-000000000324','engine-outside@example.test',now());
insert into nucleo.platform_owners(user_id) values('00000000-0000-4000-8000-000000000323');
insert into nucleo.organizations(id,public_name,kind,state,created_by) values
('10000000-0000-4000-8000-000000000321','Engine Agency','company','active','00000000-0000-4000-8000-000000000321'),
('10000000-0000-4000-8000-000000000324','Other Engine Agency','company','active','00000000-0000-4000-8000-000000000324');
insert into nucleo.organization_memberships(organization_id,user_id,role_key) values
('10000000-0000-4000-8000-000000000321','00000000-0000-4000-8000-000000000321','owner'),
('10000000-0000-4000-8000-000000000321','00000000-0000-4000-8000-000000000322','agent'),
('10000000-0000-4000-8000-000000000324','00000000-0000-4000-8000-000000000324','owner');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000321',true);
select set_config('request.jwt.claim.aal','aal2',true);
do $$ begin
 if has_function_privilege(current_user,'public.nucleo_flow_engine_reserve(uuid,uuid,uuid,text,text,text)','EXECUTE') then raise exception 'browser can reserve provider requests';end if;
 if has_function_privilege(current_user,'public.nucleo_flow_engine_settle(uuid,text,integer,integer,bigint)','EXECUTE') then raise exception 'browser can forge usage';end if;
 begin perform public.nucleo_control_flow_usage();raise exception 'tenant read platform costs';exception when insufficient_privilege then null;end;
end $$;
reset role;
set local role service_role;
do $$ begin
 if public.nucleo_flow_engine_reserve('10000000-0000-4000-8000-000000000321','00000000-0000-4000-8000-000000000321',null,'sites','fixture','demo') is not null then raise exception 'paused policy allowed request';end if;
 begin perform public.nucleo_flow_engine_reserve('10000000-0000-4000-8000-000000000321','00000000-0000-4000-8000-000000000322',null,'distribution','fixture','demo');raise exception 'agent gained management scope';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_flow_engine_reserve('10000000-0000-4000-8000-000000000324','00000000-0000-4000-8000-000000000321',null,'sites','fixture','demo');raise exception 'foreign organization allowed';exception when insufficient_privilege then null;end;
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000323',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$ begin
 begin perform public.nucleo_control_flow_policy(1,true,0,2);raise exception 'founder MFA bypass';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.aal','aal2',true);
select public.nucleo_control_flow_policy(1,true,0,2);
select public.nucleo_control_flow_grant('10000000-0000-4000-8000-000000000321',1,'Pilot test credit');
reset role;
set local role service_role;
do $$
declare r uuid; org uuid:='10000000-0000-4000-8000-000000000321'; actor uuid:='00000000-0000-4000-8000-000000000321';
begin
 r:=public.nucleo_flow_engine_reserve(org,actor,null,'distribution','fixture','demo');
 if r is null then raise exception 'grant not available';end if;
 if public.nucleo_flow_engine_reserve(org,actor,null,'sites','fixture','demo') is not null then raise exception 'duplicate in-flight request';end if;
 if not public.nucleo_flow_engine_settle(r,'failed',10,2,30) then raise exception 'failed request not logged';end if;
 if public.nucleo_flow_engine_settle(r,'completed',10,2,30) then raise exception 'ledger settlement repeated';end if;
end $$;
reset role;
update nucleo.flow_engine_requests set started_at=clock_timestamp()-interval '20 seconds';
set local role service_role;
do $$
declare r uuid; org uuid:='10000000-0000-4000-8000-000000000321'; actor uuid:='00000000-0000-4000-8000-000000000321';
begin
 r:=public.nucleo_flow_engine_reserve(org,actor,null,'sites','fixture','demo');
 if r is null then raise exception 'failure consumed credit';end if;
 if not public.nucleo_flow_engine_settle(r,'completed',100,20,200) then raise exception 'successful request not logged';end if;
end $$;
reset role;
update nucleo.flow_engine_requests set started_at=clock_timestamp()-interval '20 seconds';
set local role service_role;
do $$ begin
 if public.nucleo_flow_engine_reserve('10000000-0000-4000-8000-000000000321','00000000-0000-4000-8000-000000000321',null,'sites','fixture','demo') is not null then raise exception 'global attempt limit ignored';end if;
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000323',true);
do $$ declare u jsonb;begin
 u:=public.nucleo_control_flow_usage();
 if (u->>'attempts')::int is distinct from 2 or (u->>'completed')::int is distinct from 1 or (u->>'tokens')::int is distinct from 132 or (u->>'estimated_cost_microusd')::int is distinct from 230 then raise exception 'incorrect engine accounting: %',u;end if;
end $$;
reset role;
rollback;
select 'PASS: Flow engine scope, MFA, paused policy, grants, settlement, quota and cost accounting' as result;
