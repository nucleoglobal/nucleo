begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000171','structure-owner@example.test',now()),
('00000000-0000-4000-8000-000000000172','structure-admin@example.test',now()),
('00000000-0000-4000-8000-000000000173','structure-manager-a@example.test',now()),
('00000000-0000-4000-8000-000000000174','structure-manager-b@example.test',now()),
('00000000-0000-4000-8000-000000000175','structure-agent-a@example.test',now()),
('00000000-0000-4000-8000-000000000176','structure-agent-b@example.test',now()),
('00000000-0000-4000-8000-000000000177','structure-other@example.test',now());
insert into nucleo.organizations(id,public_name,kind,state,created_by) values
('10000000-0000-4000-8000-000000000171','Structure agency','company','pending','00000000-0000-4000-8000-000000000171'),
('10000000-0000-4000-8000-000000000177','Structure other','company','pending','00000000-0000-4000-8000-000000000177');
insert into nucleo.organization_memberships(id,organization_id,user_id,role_key) values
('20000000-0000-4000-8000-000000000171','10000000-0000-4000-8000-000000000171','00000000-0000-4000-8000-000000000171','owner'),
('20000000-0000-4000-8000-000000000172','10000000-0000-4000-8000-000000000171','00000000-0000-4000-8000-000000000172','administrator'),
('20000000-0000-4000-8000-000000000173','10000000-0000-4000-8000-000000000171','00000000-0000-4000-8000-000000000173','manager'),
('20000000-0000-4000-8000-000000000174','10000000-0000-4000-8000-000000000171','00000000-0000-4000-8000-000000000174','manager'),
('20000000-0000-4000-8000-000000000175','10000000-0000-4000-8000-000000000171','00000000-0000-4000-8000-000000000175','agent'),
('20000000-0000-4000-8000-000000000176','10000000-0000-4000-8000-000000000171','00000000-0000-4000-8000-000000000176','agent'),
('20000000-0000-4000-8000-000000000177','10000000-0000-4000-8000-000000000177','00000000-0000-4000-8000-000000000177','owner');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000172',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000171'; a uuid; b uuid; rules jsonb;
begin
 if jsonb_array_length(public.nucleo_structure_snapshot(org)->'teams')<>1 then raise exception 'primary team missing';end if;
 a:=(public.nucleo_structure_snapshot(org)->'teams'->0->>'id')::uuid;
 perform public.nucleo_structure_team(org,a,'Equipe A','20000000-0000-4000-8000-000000000173');
 b:=public.nucleo_structure_team(org,null,'Equipe B','20000000-0000-4000-8000-000000000174');
 perform set_config('nucleo.test.team_a',a::text,true);
 perform set_config('nucleo.test.team_b',b::text,true);
 perform public.nucleo_structure_move(org,'20000000-0000-4000-8000-000000000175',a,null);
 perform public.nucleo_structure_move(org,'20000000-0000-4000-8000-000000000176',b,null);
 begin perform public.nucleo_structure_move(org,'20000000-0000-4000-8000-000000000175',b,null);raise exception 'stale transfer accepted';exception when invalid_parameter_value then null;end;
 begin perform public.nucleo_panel_set_role(org,'20000000-0000-4000-8000-000000000173','administrator');raise exception 'admin privilege escalation';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_structure_team(org,null,'Wrong','20000000-0000-4000-8000-000000000177');raise exception 'foreign manager accepted';exception when invalid_parameter_value then null;end;
 rules:=jsonb_build_array(jsonb_build_object('name','Equipes','purpose','all','source','','region','','category','','start',0,'end',1440,'mode','team','targets',jsonb_build_array(jsonb_build_object('id',a,'weight',1),jsonb_build_object('id',b,'weight',1))));
 if public.nucleo_flow_scope_activate(org,null,0,rules)<>1 then raise exception 'global activation failed';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000173',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000171'; a uuid:=current_setting('nucleo.test.team_a')::uuid; b uuid:=current_setting('nucleo.test.team_b')::uuid; rules jsonb;
begin
 if jsonb_array_length(public.nucleo_structure_snapshot(org)->'teams')<>1 or public.nucleo_structure_snapshot(org)::text like '%20000000-0000-4000-8000-000000000176%' then raise exception 'team roster leak';end if;
 begin perform public.nucleo_flow_snapshot(org);raise exception 'manager accessed global Flow';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_flow_scope_snapshot(org,b);raise exception 'manager accessed other team';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_flow_scope_claim_ai(org,b);raise exception 'manager AI other team';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_structure_move(org,'20000000-0000-4000-8000-000000000175',b,a);raise exception 'manager moved agent';exception when insufficient_privilege then null;end;
 rules:='[{"name":"Roleta A","purpose":"all","source":"","region":"","category":"","start":0,"end":1440,"mode":"round_robin","targets":[{"id":"20000000-0000-4000-8000-000000000175","weight":1}]}]';
 if public.nucleo_flow_scope_activate(org,a,0,rules)<>1 then raise exception 'team activation failed';end if;
 begin perform public.nucleo_flow_scope_activate(org,a,1,jsonb_set(rules,'{0,targets,0,id}','"20000000-0000-4000-8000-000000000176"'));raise exception 'foreign team target';exception when invalid_parameter_value then null;end;
 begin perform public.nucleo_flow_scope_activate(org,b,0,rules);raise exception 'other team activation';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000174',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000171'; b uuid:=current_setting('nucleo.test.team_b')::uuid;
begin
 perform public.nucleo_flow_scope_activate(org,b,0,'[{"name":"Roleta B","purpose":"all","source":"","region":"","category":"","start":0,"end":1440,"mode":"round_robin","targets":[{"id":"20000000-0000-4000-8000-000000000176","weight":1}]}]');
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000171',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000171'; a uuid:=current_setting('nucleo.test.team_a')::uuid; b uuid:=current_setting('nucleo.test.team_b')::uuid; x jsonb; lead_a uuid:=gen_random_uuid();
begin
 x:=public.nucleo_flow_scope_register(org,null,lead_a,'Lead da A','','sale','Portal','','');
 if x->>'team_id' is distinct from a::text or x->>'assigned_member' is distinct from '20000000-0000-4000-8000-000000000175' then raise exception 'global to A failed';end if;
 x:=public.nucleo_flow_scope_register(org,null,gen_random_uuid(),'Lead da B','','sale','Portal','','');
 if x->>'team_id' is distinct from b::text or x->>'assigned_member' is distinct from '20000000-0000-4000-8000-000000000176' then raise exception 'global to B failed';end if;
 perform public.nucleo_structure_move(org,'20000000-0000-4000-8000-000000000175',b,a);
 x:=public.nucleo_flow_scope_register(org,null,gen_random_uuid(),'Lead em fila A','','sale','Portal','','');
 if x->>'team_id' is distinct from a::text or x->>'assigned_member' is not null then raise exception 'transferred agent still received A lead';end if;
 if (public.nucleo_flow_scope_snapshot(org,a)->'leads')::text not like '%Lead da A%' then raise exception 'historical lead missing';end if;
 if not exists(select 1 from jsonb_array_elements(public.nucleo_flow_scope_snapshot(org,a)->'leads') l where l->>'id'=lead_a::text and l->>'assigned_member'='20000000-0000-4000-8000-000000000175') then raise exception 'previous assignment changed';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000173',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000171'; a uuid:=current_setting('nucleo.test.team_a')::uuid; snapshot jsonb;
begin
 snapshot:=public.nucleo_flow_scope_snapshot(org,a);
 if (snapshot->'leads')::text like '%Lead da B%' or (snapshot->'members')::text like '%20000000-0000-4000-8000-000000000175%' then raise exception 'team isolation after move failed';end if;
 begin perform public.nucleo_flow_scope_register(org,current_setting('nucleo.test.team_b')::uuid,gen_random_uuid(),'Forbidden','','sale','','','');raise exception 'manager registered other team';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000171',true);
select public.nucleo_panel_set_role('10000000-0000-4000-8000-000000000171','20000000-0000-4000-8000-000000000173','agent');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000173',true);
do $$ begin
 begin perform public.nucleo_flow_scope_snapshot('10000000-0000-4000-8000-000000000171',current_setting('nucleo.test.team_a')::uuid);raise exception 'demoted manager retained access';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000177',true);
do $$ begin
 begin perform public.nucleo_structure_snapshot('10000000-0000-4000-8000-000000000171');raise exception 'cross tenant structure';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_flow_scope_snapshot('10000000-0000-4000-8000-000000000177',current_setting('nucleo.test.team_b')::uuid);raise exception 'foreign team id';exception when insufficient_privilege then null;end;
end $$;
reset role;
set local role anon;
do $$ begin if has_function_privilege(current_user,'public.nucleo_structure_move(uuid,uuid,uuid,uuid)','EXECUTE') then raise exception 'anonymous move';end if; end $$;
reset role;
rollback;
select 'PASS: team hierarchy, global/team routing, transfers, retained lead history, scoped permissions and tenant isolation' as result;
