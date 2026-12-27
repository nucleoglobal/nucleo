begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000201','crm-owner@example.test',now()),
('00000000-0000-4000-8000-000000000202','crm-manager@example.test',now()),
('00000000-0000-4000-8000-000000000203','crm-agent@example.test',now()),
('00000000-0000-4000-8000-000000000204','crm-other@example.test',now()),
('00000000-0000-4000-8000-000000000205','crm-reviewer@example.test',now()),
('00000000-0000-4000-8000-000000000206','crm-customer@example.test',now()),
('00000000-0000-4000-8000-000000000207','crm-admin@example.test',now());
insert into nucleo.platform_reviewers(user_id) values('00000000-0000-4000-8000-000000000205');
insert into nucleo.organizations(id,public_name,kind,state,created_by) values('10000000-0000-4000-8000-000000000201','CRM agency','company','pending','00000000-0000-4000-8000-000000000201');
insert into nucleo.organization_memberships(id,organization_id,user_id,role_key) values
('20000000-0000-4000-8000-000000000201','10000000-0000-4000-8000-000000000201','00000000-0000-4000-8000-000000000201','owner'),
('20000000-0000-4000-8000-000000000202','10000000-0000-4000-8000-000000000201','00000000-0000-4000-8000-000000000202','manager'),
('20000000-0000-4000-8000-000000000203','10000000-0000-4000-8000-000000000201','00000000-0000-4000-8000-000000000203','agent'),
('20000000-0000-4000-8000-000000000204','10000000-0000-4000-8000-000000000201','00000000-0000-4000-8000-000000000204','agent'),
('20000000-0000-4000-8000-000000000207','10000000-0000-4000-8000-000000000201','00000000-0000-4000-8000-000000000207','administrator');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000201',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000201'; t uuid; other uuid; v uuid;
begin
 t:=(public.nucleo_structure_snapshot(org)->'teams'->0->>'id')::uuid;
 perform public.nucleo_structure_team(org,t,'Equipe A','20000000-0000-4000-8000-000000000202');
 other:=public.nucleo_structure_team(org,null,'Equipe B',null);
 perform public.nucleo_structure_move(org,'20000000-0000-4000-8000-000000000203',t,null);
 perform public.nucleo_structure_move(org,'20000000-0000-4000-8000-000000000204',other,null);
 perform public.nucleo_panel_set_permission(org,'20000000-0000-4000-8000-000000000202','listing.publish','own');
 perform public.nucleo_panel_set_policy(org,'listing.publish','manager','direct');
 v:=public.nucleo_submit_verification(org,'201-J','PR','12345678000190');
 perform set_config('nucleo.test.crm_v',v::text,true);
 perform public.nucleo_flow_scope_activate(org,null,0,'[{"name":"Imóvel próprio","purpose":"all","source":"Portal","region":"","category":"","start":0,"end":1440,"mode":"own","targets":[]}]');
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000205',true);
select set_config('request.jwt.claim.aal','aal2',true);
select public.nucleo_review_verification(current_setting('nucleo.test.crm_v')::uuid,'verified','Fixture source','Test only');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000202',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000201'; l uuid;
begin
 l:=public.nucleo_panel_create_draft(org,'apartment','sale','Manager property',45000000);
 perform public.nucleo_save_listing_intake(l,0,'{"street":"Rua CRM","street_number":"11","complement":"Apto 2","postal_code":"80000000","neighborhood":"Centro","city":"Curitiba","uf":"PR"}');
 if public.nucleo_request_release(l)<>'ready' then raise exception 'manager cannot publish own authorized listing';end if;
 perform set_config('nucleo.test.crm_group',public.nucleo_public_catalog()->'items'->0->>'id',true);
 perform public.nucleo_crm_create_own(org,'30000000-0000-4000-8000-000000000201','Personal manager lead','41999999999','sale',public.nucleo_listing_intake(l)->>'reference_code');
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000203',true);
select public.nucleo_crm_create_own('10000000-0000-4000-8000-000000000201','30000000-0000-4000-8000-000000000203','Team agent lead','agent@example.test','sale');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000204',true);
select public.nucleo_crm_create_own('10000000-0000-4000-8000-000000000201','30000000-0000-4000-8000-000000000204','Other team lead','other@example.test','sale');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000206',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000201'; g uuid:=current_setting('nucleo.test.crm_group')::uuid; l uuid;
begin
 perform public.nucleo_complete_registration('Portal customer','consumer',null);
 begin perform public.nucleo_crm_portal_interest(g,org,'sale','customer@example.test',false);raise exception 'missing consent accepted';exception when insufficient_privilege then null;end;
 l:=public.nucleo_crm_portal_interest(g,org,'sale','customer@example.test',true);
 if public.nucleo_crm_portal_interest(g,org,'sale','customer@example.test',true) is distinct from l then raise exception 'duplicate portal contact';end if;
 perform set_config('nucleo.test.crm_portal',l::text,true);
 begin perform public.nucleo_crm_search(org);raise exception 'consumer CRM access';exception when insufficient_privilege then null;end;
end $$;
reset role;
do $$ begin
 if (select count(*) from nucleo.portal_contact_consents where lead_id=current_setting('nucleo.test.crm_portal')::uuid and actor_id='00000000-0000-4000-8000-000000000206' and organization_id='10000000-0000-4000-8000-000000000201')<>1 then raise exception 'contact consent not persisted';end if;
 if has_function_privilege('authenticated','nucleo.nucleo_crm_portal_interest(uuid,uuid,text,text)','execute') then raise exception 'old consent bypass accessible';end if;
end $$;
update nucleo.flow_leads set created_at=statement_timestamp()-interval '16 minutes' where id in ('30000000-0000-4000-8000-000000000203','30000000-0000-4000-8000-000000000204');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000202',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000201'; x jsonb;
begin
 if (public.nucleo_crm_search(org,'mine')->>'total')::int<>2 then raise exception 'manager own view includes wrong leads';end if;
 if (public.nucleo_crm_search(org,'team')->>'total')::int<>1 then raise exception 'manager team view wrong';end if;
 if (public.nucleo_crm_search(org,'all')->>'total')::int<>3 then raise exception 'manager scope wrong';end if;
 if (public.nucleo_crm_alerts(org)->>'overdue')::int<>1 then raise exception 'manager alert scope wrong';end if;
 x:=public.nucleo_crm_search(org,'all','overdue')->'items'->0;
 if x->>'id' is distinct from '30000000-0000-4000-8000-000000000203' or x->>'can_edit' is distinct from 'false' then raise exception 'team oversight incorrect';end if;
 begin perform public.nucleo_crm_update(org,'30000000-0000-4000-8000-000000000203',0,'contacted','Unauthorized',null,true);raise exception 'manager recorded contact for agent';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000207',true);
do $$ begin
 if (public.nucleo_crm_alerts('10000000-0000-4000-8000-000000000201')->>'overdue')::int<>2 then raise exception 'administrator not alerted';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000201',true);
do $$ begin
 if (public.nucleo_crm_search('10000000-0000-4000-8000-000000000201')->>'total')::int<>4 or (public.nucleo_crm_alerts('10000000-0000-4000-8000-000000000201')->>'overdue')::int<>2 then raise exception 'director scope wrong';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000203',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000201'; l uuid:='30000000-0000-4000-8000-000000000203';
begin
 if (public.nucleo_crm_search(org,'all')->>'total')::int<>1 then raise exception 'agent read other leads';end if;
 begin perform public.nucleo_crm_update(org,l,0,'visit','No first contact',null,false);raise exception 'contact bypass';exception when invalid_parameter_value then null;end;
 perform public.nucleo_crm_update(org,l,0,'contacted','First contact completed',null,true);
 if (public.nucleo_crm_alerts(org)->>'overdue')::int<>0 or public.nucleo_crm_search(org)->'items'->0->>'first_contact_at' is null then raise exception 'first contact failed';end if;
 begin perform public.nucleo_crm_update(org,l,0,'contacted','Stale revision',null,true);raise exception 'stale revision accepted';exception when invalid_parameter_value then null;end;
end $$;
reset role;
set local role anon;
do $$ begin
 if has_function_privilege(current_user,'public.nucleo_crm_search(uuid,text,text,text,uuid,int)','EXECUTE') or has_function_privilege(current_user,'public.nucleo_crm_portal_interest(uuid,uuid,text,text,boolean)','EXECUTE') then raise exception 'anonymous CRM access';end if;
end $$;
reset role;
rollback;
select 'PASS: CRM personal and scoped team leads, portal own routing, real contact SLA, manager and director alerts, authorization and concurrency' as result;
