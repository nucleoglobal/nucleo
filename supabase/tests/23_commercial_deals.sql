begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000211','deals-owner@example.test',now()),
('00000000-0000-4000-8000-000000000212','deals-manager-a@example.test',now()),
('00000000-0000-4000-8000-000000000213','deals-agent-a@example.test',now()),
('00000000-0000-4000-8000-000000000214','deals-agent-b@example.test',now()),
('00000000-0000-4000-8000-000000000215','deals-admin@example.test',now()),
('00000000-0000-4000-8000-000000000216','deals-manager-b@example.test',now()),
('00000000-0000-4000-8000-000000000217','deals-outsider@example.test',now());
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
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000213',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000211'; lead uuid:='30000000-0000-4000-8000-000000000211'; did uuid; item_id uuid; snap jsonb;
begin
 if public.nucleo_deal_candidate(org,lead)->>'name' is distinct from 'Team A customer' then raise exception 'candidate missing';end if;
 did:=public.nucleo_deal_create(org,lead,current_setting('nucleo.test.deals_code_a'));
 if public.nucleo_deal_create(org,lead,current_setting('nucleo.test.deals_code_a')) is distinct from did then raise exception 'duplicate deal';end if;
 perform set_config('nucleo.test.deal_a',did::text,true);
 perform public.nucleo_deal_mutate(org,did,0,'visit',null,null,now()+interval '1 day',null,'First visit',null);
 snap:=public.nucleo_deal_detail(org,did,1);
 item_id:=(snap->'items'->0->>'id')::uuid;
 if (public.nucleo_deal_search(org,'mine','agenda','',1)->>'total')::int<>1 then raise exception 'agenda missing visit';end if;
 if snap->'items'->0->>'state' is distinct from 'scheduled' or (snap->>'revision')::int<>1 then raise exception 'visit missing';end if;
 begin perform public.nucleo_deal_mutate(org,did,0,'item_state',item_id,'completed',null,null,'',null);raise exception 'stale revision accepted';exception when invalid_parameter_value then null;end;
 perform public.nucleo_deal_mutate(org,did,1,'item_state',item_id,'completed',null,null,'',null);
 perform public.nucleo_deal_mutate(org,did,2,'proposal',null,null,null,42000000,'Financing',null);
 snap:=public.nucleo_deal_detail(org,did,1);
 select (j.value->>'id')::uuid into item_id from jsonb_array_elements(snap->'items') as j(value) where j.value->>'kind'='proposal';
 perform public.nucleo_deal_mutate(org,did,3,'item_state',item_id,'accepted',null,null,'',null);
 perform public.nucleo_deal_mutate(org,did,4,'close',null,null,null,42000000,'Confirmed sale',timezone('America/Sao_Paulo',now())::date);
 snap:=public.nucleo_deal_detail(org,did,1);
 if snap->>'state' is distinct from 'closed' or (snap->>'final_cents')::bigint<>42000000 or (snap->>'total')::int<>2 then raise exception 'closing not persisted';end if;
 begin perform public.nucleo_deal_mutate(org,did,5,'proposal',null,null,null,50000000,'',null);raise exception 'closed deal mutated';exception when invalid_parameter_value then null;end;
 begin perform public.nucleo_deal_mutate(org,did,5,'reopen',null,null,null,null,'Correction',null);raise exception 'agent reopened deal';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_deal_candidate(org,'30000000-0000-4000-8000-000000000212');raise exception 'other client exposed';exception when insufficient_privilege then null;end;
 if has_table_privilege(current_user,'nucleo.commercial_deals','SELECT') or has_table_privilege(current_user,'nucleo.commercial_deal_items','INSERT') or has_table_privilege(current_user,'nucleo.commercial_deal_events','DELETE') then raise exception 'direct SQL allowed';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000214',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000211'; did uuid;
begin
 did:=public.nucleo_deal_create(org,'30000000-0000-4000-8000-000000000212',current_setting('nucleo.test.deals_code_b'));
 perform set_config('nucleo.test.deal_b',did::text,true);
 if (public.nucleo_deal_search(org,'all','all','',1)->>'total')::int<>1 then raise exception 'agent isolation failed';end if;
 begin perform public.nucleo_deal_detail(org,current_setting('nucleo.test.deal_a')::uuid,1);raise exception 'other team deal read';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000212',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000211'; snap jsonb;
begin
 snap:=public.nucleo_deal_search(org,'all','all','',1);
 if (snap->>'total')::int<>1 or snap::text like '%Team B customer%' or snap::text like '%private-a@example.test%' then raise exception 'manager scope leak';end if;
 begin perform public.nucleo_deal_mutate(org,current_setting('nucleo.test.deal_b')::uuid,0,'cancel',null,null,null,null,'Not allowed',null);raise exception 'manager other team write';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000215',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000211'; did uuid:=current_setting('nucleo.test.deal_a')::uuid;
begin
 if (public.nucleo_deal_search(org,'all','all','',1)->>'total')::int<>2 then raise exception 'admin global view incomplete';end if;
 perform public.nucleo_deal_mutate(org,did,5,'reopen',null,null,null,null,'Correction',null);
 if public.nucleo_deal_detail(org,did,1)->>'state' is distinct from 'open' then raise exception 'admin reopen failed';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000217',true);
do $$ begin
 begin perform public.nucleo_deal_search('10000000-0000-4000-8000-000000000211','all','all','',1);raise exception 'cross tenant read';exception when insufficient_privilege then null;end;
end $$;
reset role;
do $$ begin
 if (select count(*) from nucleo.commercial_deal_events e where e.deal_id=current_setting('nucleo.test.deal_a')::uuid)<>7 then raise exception 'audit history incomplete';end if;
end $$;
set local role anon;
do $$ begin
 if has_function_privilege(current_user,'public.nucleo_deal_search(uuid,text,text,text,int)','EXECUTE') or has_function_privilege(current_user,'public.nucleo_deal_mutate(uuid,uuid,bigint,text,uuid,text,timestamptz,bigint,text,date)','EXECUTE') then raise exception 'anonymous RPC access';end if;
end $$;
reset role;
rollback;
select 'PASS: deals, visit and proposal lifecycle, revision, audit, team and tenant isolation' as result;
