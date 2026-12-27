begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000161','flow-owner@example.test',now()),
('00000000-0000-4000-8000-000000000162','flow-manager@example.test',now()),
('00000000-0000-4000-8000-000000000163','flow-agent@example.test',now()),
('00000000-0000-4000-8000-000000000164','flow-other@example.test',now());
insert into nucleo.organizations(id,public_name,kind,state,created_by) values
('10000000-0000-4000-8000-000000000161','Flow agency','company','pending','00000000-0000-4000-8000-000000000161'),
('10000000-0000-4000-8000-000000000164','Another agency','company','pending','00000000-0000-4000-8000-000000000164');
insert into nucleo.organization_memberships(id,organization_id,user_id,role_key) values
('20000000-0000-4000-8000-000000000161','10000000-0000-4000-8000-000000000161','00000000-0000-4000-8000-000000000161','owner'),
('20000000-0000-4000-8000-000000000162','10000000-0000-4000-8000-000000000161','00000000-0000-4000-8000-000000000162','administrator'),
('20000000-0000-4000-8000-000000000163','10000000-0000-4000-8000-000000000161','00000000-0000-4000-8000-000000000163','agent'),
('20000000-0000-4000-8000-000000000164','10000000-0000-4000-8000-000000000164','00000000-0000-4000-8000-000000000164','owner');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000162',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000161'; rules jsonb; x jsonb; lid uuid;
begin
 rules:='[{"name":"Carteira","purpose":"all","source":"Cadastro manual","region":"","category":"","start":0,"end":1440,"mode":"own","targets":[]},{"name":"Vendas","purpose":"sale","source":"","region":"","category":"","start":0,"end":1440,"mode":"round_robin","targets":[{"id":"20000000-0000-4000-8000-000000000163","weight":2},{"id":"20000000-0000-4000-8000-000000000162","weight":1}]}]';
 for i in 1..6 loop
  if not public.nucleo_flow_claim_ai(org) then raise exception 'throttle rejected initial claim';end if;
 end loop;
 if public.nucleo_flow_claim_ai(org) then raise exception 'provider throttle failed';end if;
 if (public.nucleo_flow_snapshot(org)->>'revision')::int<>0 then raise exception 'unexpected initial version';end if;
 if public.nucleo_flow_activate(org,0,rules)<>1 then raise exception 'manager activation failed';end if;
 begin perform public.nucleo_flow_activate(org,0,rules);raise exception 'stale activation accepted';exception when invalid_parameter_value then null;end;
 begin perform public.nucleo_flow_activate(org,1,jsonb_set(rules,'{1,targets,0,id}','"20000000-0000-4000-8000-000000000164"'));raise exception 'external target accepted';exception when invalid_parameter_value then null;end;
 for i in 1..3 loop
  lid:=gen_random_uuid();
  x:=public.nucleo_flow_register_lead(org,lid,'Lead teste','contact fixture','sale','Portal','Curitiba','apartment');
  if x->>'assigned_member' is distinct from (case when i<3 then '20000000-0000-4000-8000-000000000163' else '20000000-0000-4000-8000-000000000162' end) then raise exception 'weighted rotation failed';end if;
  if public.nucleo_flow_register_lead(org,lid,'Lead teste','contact fixture','sale','Portal','Curitiba','apartment') is distinct from x then raise exception 'idempotency failed';end if;
 end loop;
 x:=public.nucleo_flow_register_lead(org,gen_random_uuid(),'Lead sem regra','','rent','Portal','','');
 if x->>'assigned_member' is not null then raise exception 'unmatched lead assigned';end if;
 if (public.nucleo_flow_snapshot(org)->>'total')::int<>4 then raise exception 'duplicate lead';end if;
 if public.nucleo_flow_snapshot(org)::text like '%contact fixture%' then raise exception 'unnecessary contact exposed';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000163',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000161'; x jsonb;
begin
 begin perform public.nucleo_flow_snapshot(org);raise exception 'agent can read routing administration';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_flow_activate(org,1,'[]');raise exception 'agent can activate';exception when insufficient_privilege then null;end;
 x:=public.nucleo_flow_register_lead(org,gen_random_uuid(),'Lead próprio','','rent','Cadastro manual','','');
 if x->>'assigned_member' is distinct from '20000000-0000-4000-8000-000000000163' then raise exception 'own routing failed';end if;
end $$;
reset role;
update nucleo.organization_memberships set state='revoked',revoked_at=now() where id='20000000-0000-4000-8000-000000000163';
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000162',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000161'; x jsonb;
begin
 x:=public.nucleo_flow_register_lead(org,gen_random_uuid(),'Lead após revogação','','sale','Portal','','');
 if x->>'assigned_member' is distinct from '20000000-0000-4000-8000-000000000162' then raise exception 'revoked target assigned';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000164',true);
do $$ begin
 begin perform public.nucleo_flow_snapshot('10000000-0000-4000-8000-000000000161');raise exception 'cross tenant read';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_flow_register_lead('10000000-0000-4000-8000-000000000161',gen_random_uuid(),'Cross tenant','','sale','','','');raise exception 'cross tenant create';exception when insufficient_privilege then null;end;
end $$;
reset role;
set local role anon;
do $$ begin if has_function_privilege(current_user,'public.nucleo_flow_activate(uuid,bigint,jsonb)','EXECUTE') then raise exception 'anonymous activation';end if;end $$;
reset role;
rollback;
select 'PASS: Flow versioning, weighted rotation, priority, ownership, idempotency, revocation and tenant isolation' as result;
