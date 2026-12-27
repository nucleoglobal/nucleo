begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000211','performance-owner@example.test',now()),
('00000000-0000-4000-8000-000000000212','performance-manager-a@example.test',now()),
('00000000-0000-4000-8000-000000000213','performance-agent-a@example.test',now()),
('00000000-0000-4000-8000-000000000214','performance-agent-b@example.test',now()),
('00000000-0000-4000-8000-000000000215','performance-admin@example.test',now()),
('00000000-0000-4000-8000-000000000216','performance-manager-b@example.test',now()),
('00000000-0000-4000-8000-000000000217','performance-outsider@example.test',now());
insert into nucleo.organizations(id,public_name,kind,state,created_by) values
('10000000-0000-4000-8000-000000000211','Performance agency','company','pending','00000000-0000-4000-8000-000000000211'),
('10000000-0000-4000-8000-000000000217','Outside performance','company','pending','00000000-0000-4000-8000-000000000217');
insert into nucleo.organization_memberships(id,organization_id,user_id,role_key) values
('20000000-0000-4000-8000-000000000211','10000000-0000-4000-8000-000000000211','00000000-0000-4000-8000-000000000211','owner'),
('20000000-0000-4000-8000-000000000212','10000000-0000-4000-8000-000000000211','00000000-0000-4000-8000-000000000212','manager'),
('20000000-0000-4000-8000-000000000213','10000000-0000-4000-8000-000000000211','00000000-0000-4000-8000-000000000213','agent'),
('20000000-0000-4000-8000-000000000214','10000000-0000-4000-8000-000000000211','00000000-0000-4000-8000-000000000214','agent'),
('20000000-0000-4000-8000-000000000215','10000000-0000-4000-8000-000000000211','00000000-0000-4000-8000-000000000215','administrator'),
('20000000-0000-4000-8000-000000000216','10000000-0000-4000-8000-000000000211','00000000-0000-4000-8000-000000000216','manager'),
('20000000-0000-4000-8000-000000000217','10000000-0000-4000-8000-000000000217','00000000-0000-4000-8000-000000000217','owner');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000211',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000211'; ta uuid; tb uuid;
begin
 ta:=(public.nucleo_structure_snapshot(org)->'teams'->0->>'id')::uuid;
 perform public.nucleo_structure_team(org,ta,'Performance A','20000000-0000-4000-8000-000000000212');
 tb:=public.nucleo_structure_team(org,null,'Performance B','20000000-0000-4000-8000-000000000216');
 perform public.nucleo_structure_move(org,'20000000-0000-4000-8000-000000000213',ta,null);
 perform public.nucleo_structure_move(org,'20000000-0000-4000-8000-000000000214',tb,null);
 perform set_config('nucleo.test.performance_a',ta::text,true);
 perform set_config('nucleo.test.performance_b',tb::text,true);
 perform public.nucleo_performance_set_goal(org,'2026-12-01','organization',org,'closed',10);
end $$;
reset role;
-- Fixed timestamps: first contact and stage events are measured in the month,
-- leads of a previous month never inflate the December acquisition cohort.
insert into nucleo.flow_leads(id,organization_id,name,contact,purpose,source,region,category,created_by_member,assigned_member,revision,team_id,created_at,first_contact_at,crm_stage) values
('30000000-0000-4000-8000-000000000211','10000000-0000-4000-8000-000000000211','Team A customer','private-a@example.test','sale','Portal','','','20000000-0000-4000-8000-000000000213','20000000-0000-4000-8000-000000000213',0,current_setting('nucleo.test.performance_a')::uuid,'2026-12-05 12:00:00-03','2026-12-05 12:10:00-03','won'),
('30000000-0000-4000-8000-000000000212','10000000-0000-4000-8000-000000000211','Team B customer','private-b@example.test','sale','Portal','','','20000000-0000-4000-8000-000000000214','20000000-0000-4000-8000-000000000214',0,current_setting('nucleo.test.performance_b')::uuid,'2026-12-05 12:00:00-03','2026-12-05 12:30:00-03','proposal'),
('30000000-0000-4000-8000-000000000213','10000000-0000-4000-8000-000000000211','Manager personal','private-manager@example.test','sale','Cadastro próprio','','','20000000-0000-4000-8000-000000000212','20000000-0000-4000-8000-000000000212',0,null,'2026-12-05 12:00:00-03',null,'new'),
('30000000-0000-4000-8000-000000000214','10000000-0000-4000-8000-000000000211','Old cohort','private-old@example.test','sale','Portal','','','20000000-0000-4000-8000-000000000213','20000000-0000-4000-8000-000000000213',0,current_setting('nucleo.test.performance_a')::uuid,'2026-11-05 12:00:00-03','2026-11-05 12:10:00-03','proposal');
insert into nucleo.crm_events(lead_id,actor_id,event,before_stage,after_stage,occurred_at) values
('30000000-0000-4000-8000-000000000211','00000000-0000-4000-8000-000000000213','updated','contacted','visit','2026-12-05 13:00:00-03'),
('30000000-0000-4000-8000-000000000211','00000000-0000-4000-8000-000000000213','updated','visit','proposal','2026-12-06 13:00:00-03'),
('30000000-0000-4000-8000-000000000211','00000000-0000-4000-8000-000000000213','updated','proposal','won','2026-12-07 13:00:00-03'),
('30000000-0000-4000-8000-000000000211','00000000-0000-4000-8000-000000000213','updated','won','won','2026-12-08 13:00:00-03'),
('30000000-0000-4000-8000-000000000212','00000000-0000-4000-8000-000000000214','updated','contacted','proposal','2026-12-06 13:00:00-03'),
('30000000-0000-4000-8000-000000000214','00000000-0000-4000-8000-000000000213','updated','contacted','proposal','2026-12-06 13:00:00-03');
insert into nucleo.canonical_properties(id,category) values('40000000-0000-4000-8000-000000000211','house'),('40000000-0000-4000-8000-000000000212','house');
insert into nucleo.listings(id,organization_id,property_id,created_by_membership_id,assigned_membership_id,purpose,title,price_cents,created_at) values
('50000000-0000-4000-8000-000000000211','10000000-0000-4000-8000-000000000211','40000000-0000-4000-8000-000000000211','20000000-0000-4000-8000-000000000213','20000000-0000-4000-8000-000000000213','sale','Team A listing',40000000,'2026-12-05 12:00:00-03'),
('50000000-0000-4000-8000-000000000212','10000000-0000-4000-8000-000000000211','40000000-0000-4000-8000-000000000212','20000000-0000-4000-8000-000000000214','20000000-0000-4000-8000-000000000214','sale','Team B listing',40000000,'2026-12-05 12:00:00-03');
insert into nucleo.listing_private_management(listing_id,exclusive,"authorization",owner_name) values('50000000-0000-4000-8000-000000000211',true,'written','Private owner');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000212',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000211'; ta uuid:=current_setting('nucleo.test.performance_a')::uuid; tb uuid:=current_setting('nucleo.test.performance_b')::uuid; s jsonb; v jsonb;
begin
 s:=public.nucleo_performance_snapshot(org,'2026-12-01');v:=s->'values';
 if s->>'scope' is distinct from 'managed' or (v->>'leads')::int<>1 or (v->>'contacts')::int<>1 or (v->>'proposals')::int<>2 or (v->>'closed')::int<>1 or (v->>'listings')::int<>1 or (v->>'exclusive')::int<>1 or (v->>'avg_minutes')::numeric<>10 then raise exception 'manager A incorrect scope: %',s;end if;
 if s::text like '%20000000-0000-4000-8000-000000000214%' or s::text like '%'||tb::text||'%' or s::text like '%private-a@example.test%' or s::text like '%Private owner%' then raise exception 'scope or private information leak';end if;
 if (public.nucleo_performance_snapshot(org,'2026-12-01','mine')->'values'->>'leads')::int<>1 then raise exception 'manager own view failed';end if;
 perform public.nucleo_performance_set_goal(org,'2026-12-01','team',ta,'listings',12);
 perform public.nucleo_performance_set_goal(org,'2026-12-01','member','20000000-0000-4000-8000-000000000213','exclusive',4);
 if (public.nucleo_performance_snapshot(org,'2026-12-01',ta::text)->'goal_scope'->'goals'->>'listings')::int<>12 then raise exception 'team goal missing';end if;
 begin perform public.nucleo_performance_snapshot(org,'2026-12-01','organization');raise exception 'manager global view';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_performance_snapshot(org,'2026-12-01',tb::text);raise exception 'manager other team';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_performance_set_goal(org,'2026-12-01','team',tb,'closed',9);raise exception 'manager wrote other goal';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_performance_set_goal(org,'2026-12-01','member','20000000-0000-4000-8000-000000000214','leads',10);raise exception 'manager wrote other member goal';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000216',true);
do $$ begin
 if (public.nucleo_performance_snapshot('10000000-0000-4000-8000-000000000211','2026-12-01')->'values'->>'avg_minutes')::numeric<>30 then raise exception 'manager B isolation failed';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000213',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000211'; s jsonb;
begin
 s:=public.nucleo_performance_snapshot(org,'2026-12-01');
 if s->>'scope' is distinct from 'mine' or (s->'values'->>'leads')::int<>1 or (s->'goal_scope'->'goals'->>'exclusive')::int<>4 or s->'goal_scope'->>'can_set' is distinct from 'false' then raise exception 'personal result or goal failed';end if;
 begin perform public.nucleo_performance_snapshot(org,'2026-12-01','organization');raise exception 'agent global access';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_performance_set_goal(org,'2026-12-01','member','20000000-0000-4000-8000-000000000213','exclusive',1);raise exception 'agent edits own goal';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000215',true);
do $$ declare s jsonb;begin
 s:=public.nucleo_performance_snapshot('10000000-0000-4000-8000-000000000211','2026-12-01');
 if (s->'values'->>'leads')::int<>3 or (s->'values'->>'listings')::int<>2 or (s->'values'->>'avg_minutes')::numeric<>20 or (s->'goal_scope'->'goals'->>'closed')::int<>10 then raise exception 'admin global metrics incorrect: %',s;end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000211',true);
select public.nucleo_structure_move('10000000-0000-4000-8000-000000000211','20000000-0000-4000-8000-000000000213',current_setting('nucleo.test.performance_b')::uuid,current_setting('nucleo.test.performance_a')::uuid);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000216',true);
do $$ begin
 if (public.nucleo_performance_snapshot('10000000-0000-4000-8000-000000000211','2026-12-01')->'values'->>'listings')::int<>1 or (public.nucleo_performance_snapshot('10000000-0000-4000-8000-000000000211','2026-12-01')->'values'->>'leads')::int<>1 then raise exception 'historical performance moved to other team';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000217',true);
do $$ begin
 begin perform public.nucleo_performance_snapshot('10000000-0000-4000-8000-000000000211','2026-12-01');raise exception 'cross tenant dashboard';exception when insufficient_privilege then null;end;
end $$;
reset role;
set local role anon;
do $$ begin
 if has_function_privilege(current_user,'public.nucleo_performance_snapshot(uuid,date,text)','EXECUTE') or has_function_privilege(current_user,'public.nucleo_performance_set_goal(uuid,date,text,uuid,text,integer)','EXECUTE') then raise exception 'anonymous performance access';end if;
end $$;
reset role;
rollback;
select 'PASS: performance scope, monthly metrics, goal boundaries, immutable team history and private field isolation' as result;
