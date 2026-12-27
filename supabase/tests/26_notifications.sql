begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000211','finance-owner@example.test',now()),
('00000000-0000-4000-8000-000000000212','finance-manager-a@example.test',now()),
('00000000-0000-4000-8000-000000000213','finance-agent-a@example.test',now()),
('00000000-0000-4000-8000-000000000214','finance-agent-b@example.test',now()),
('00000000-0000-4000-8000-000000000215','finance-admin@example.test',now()),
('00000000-0000-4000-8000-000000000216','finance-manager-b@example.test',now()),
('00000000-0000-4000-8000-000000000217','finance-outsider@example.test',now());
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
 perform set_config('nucleo.test.deals_a',ta::text,true);
 perform set_config('nucleo.test.deals_b',tb::text,true);

end $$;
reset role;
insert into nucleo.flow_leads(id,organization_id,name,contact,purpose,source,region,category,created_by_member,assigned_member,revision,team_id,created_at,first_contact_at,crm_stage) values
('30000000-0000-4000-8000-000000000211','10000000-0000-4000-8000-000000000211','Team A customer','private-a@example.test','sale','Portal','','','20000000-0000-4000-8000-000000000213','20000000-0000-4000-8000-000000000213',0,current_setting('nucleo.test.deals_a')::uuid,'2026-12-05 12:00:00-03','2026-12-05 12:10:00-03','won'),
('30000000-0000-4000-8000-000000000212','10000000-0000-4000-8000-000000000211','Team B customer','private-b@example.test','sale','Portal','','','20000000-0000-4000-8000-000000000214','20000000-0000-4000-8000-000000000214',0,current_setting('nucleo.test.deals_b')::uuid,'2026-12-05 12:00:00-03','2026-12-05 12:30:00-03','proposal'),
('30000000-0000-4000-8000-000000000213','10000000-0000-4000-8000-000000000211','Manager personal','private-manager@example.test','sale','Cadastro próprio','','','20000000-0000-4000-8000-000000000212','20000000-0000-4000-8000-000000000212',0,null,'2026-12-05 12:00:00-03',null,'new'),
('30000000-0000-4000-8000-000000000214','10000000-0000-4000-8000-000000000211','Old cohort','private-old@example.test','sale','Portal','','','20000000-0000-4000-8000-000000000213','20000000-0000-4000-8000-000000000213',0,current_setting('nucleo.test.deals_a')::uuid,'2026-11-05 12:00:00-03','2026-11-05 12:10:00-03','proposal');
insert into nucleo.canonical_properties(id,category) values('40000000-0000-4000-8000-000000000211','house'),('40000000-0000-4000-8000-000000000212','house');
insert into nucleo.listings(id,organization_id,property_id,created_by_membership_id,assigned_membership_id,purpose,title,price_cents,created_at) values
('50000000-0000-4000-8000-000000000211','10000000-0000-4000-8000-000000000211','40000000-0000-4000-8000-000000000211','20000000-0000-4000-8000-000000000213','20000000-0000-4000-8000-000000000213','sale','Team A listing',40000000,'2026-12-05 12:00:00-03'),
('50000000-0000-4000-8000-000000000212','10000000-0000-4000-8000-000000000211','40000000-0000-4000-8000-000000000212','20000000-0000-4000-8000-000000000214','20000000-0000-4000-8000-000000000214','sale','Team B listing',40000000,'2026-12-05 12:00:00-03');

select set_config('nucleo.test.deals_code_a',(select reference_code from nucleo.listings where id='50000000-0000-4000-8000-000000000211'),true);
select set_config('nucleo.test.deals_code_b',(select reference_code from nucleo.listings where id='50000000-0000-4000-8000-000000000212'),true);

update nucleo.flow_leads set created_at=now()-interval '16 minutes',first_contact_at=null,crm_stage='new' where id in ('30000000-0000-4000-8000-000000000211','30000000-0000-4000-8000-000000000212');
update nucleo.flow_leads set created_at=now()-interval '1 minute' where id='30000000-0000-4000-8000-000000000213';
insert into nucleo.listing_price_requests(id,organization_id,listing_id,requester_membership_id,old_price_cents,proposed_price_cents,base_version,policy_event_count,reason)
values('60000000-0000-4000-8000-000000000261','10000000-0000-4000-8000-000000000211','50000000-0000-4000-8000-000000000211','20000000-0000-4000-8000-000000000213',40000000,42000000,1,0,'Price test');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000213',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000211'; result jsonb; a text:='lead-overdue:30000000-0000-4000-8000-000000000211'; b text:='lead-overdue:30000000-0000-4000-8000-000000000212';
begin
 result:=public.nucleo_notifications(org,'all',1);
 if not exists(select 1 from jsonb_array_elements(result->'items') j(value) where j.value->>'notification_key'=a and (j.value->>'urgent')::boolean and not (j.value->>'is_read')::boolean) then raise exception 'own overdue missing';end if;
 if exists(select 1 from jsonb_array_elements(result->'items') j(value) where j.value->>'notification_key'=b) then raise exception 'cross-team data exposed';end if;
 perform public.nucleo_notification_read(org,a);
 result:=public.nucleo_notifications(org,'pending',1);
 if not exists(select 1 from jsonb_array_elements(result->'items') j(value) where j.value->>'notification_key'=a and (j.value->>'is_read')::boolean) then raise exception 'read removed unresolved lead';end if;
 perform public.nucleo_notification_read(org,null);
 if (public.nucleo_notifications(org,'unread',1)->>'unread')::int<>0 then raise exception 'mark all failed';end if;
 begin perform public.nucleo_notification_read(org,b);raise exception 'cross-team read accepted';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_notification_lead(org,'30000000-0000-4000-8000-000000000212');raise exception 'cross-team direct lead';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_verification_status(org);raise exception 'agent verification visible';exception when insufficient_privilege then null;end;
 begin perform 1 from nucleo.notification_reads;raise exception 'direct reads allowed';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000212',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000211'; result jsonb;
begin
 result:=public.nucleo_notifications(org,'unread',1);
 if not exists(select 1 from jsonb_array_elements(result->'items') j(value) where j.value->>'notification_key'='lead-overdue:30000000-0000-4000-8000-000000000211') then raise exception 'manager missing unread team alert';end if;
 if exists(select 1 from jsonb_array_elements(result->'items') j(value) where j.value->>'target_id'='30000000-0000-4000-8000-000000000212') then raise exception 'other team exposed';end if;
 begin perform public.nucleo_notification_price(org,'60000000-0000-4000-8000-000000000261');raise exception 'manager price visible';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000215',true);
do $$
begin
 begin perform public.nucleo_verification_status('10000000-0000-4000-8000-000000000211');raise exception 'admin verification visible';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000211',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000211'; result jsonb;
begin
 result:=public.nucleo_notifications(org,'all',1);
 if not exists(select 1 from jsonb_array_elements(result->'items') j(value) where j.value->>'notification_key'='lead-overdue:30000000-0000-4000-8000-000000000212') then raise exception 'owner global alert missing';end if;
 if not exists(select 1 from jsonb_array_elements(result->'items') j(value) where j.value->>'notification_key'='price:60000000-0000-4000-8000-000000000261:pending') then raise exception 'owner price alert missing';end if;
 if public.nucleo_notification_price(org,'60000000-0000-4000-8000-000000000261')->>'state' is distinct from 'pending' then raise exception 'price detail missing';end if;
 if public.nucleo_verification_status(org)->>'kind' is distinct from 'company' then raise exception 'owner verification unavailable';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000217',true);
do $$ begin
 begin perform public.nucleo_notifications('10000000-0000-4000-8000-000000000211','all',1);raise exception 'foreign org exposed';exception when insufficient_privilege then null;end;
end $$;
reset role;
set local role anon;
do $$ begin
 begin perform public.nucleo_notifications('10000000-0000-4000-8000-000000000211','all',1);raise exception 'anonymous allowed';exception when insufficient_privilege then null;end;
end $$;
reset role;
rollback;
select 'PASS: individual read state, active pendencies, team isolation, destination authorization and director-only verification' as result;
