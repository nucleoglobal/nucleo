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

set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000213',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000211'; did uuid;
begin
 did:=public.nucleo_deal_create(org,'30000000-0000-4000-8000-000000000211',current_setting('nucleo.test.deals_code_a'));
 perform public.nucleo_deal_mutate(org,did,0,'close',null,null,null,40000000,'Sale',timezone('America/Sao_Paulo',now())::date);
 perform set_config('nucleo.test.finance_deal',did::text,true);
 if public.nucleo_finance_snapshot(org,'','all',1,null,'')->>'view' is distinct from 'mine' then raise exception 'broker scope';end if;
 begin perform public.nucleo_finance_snapshot(org,'organization','all',1,null,'');raise exception 'agent global finance';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_finance_rule_create(org,'Unauthorized','sale','internal',600,0,0,2000,3500,0,0,0);raise exception 'agent rule';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000215',true);
do $$ begin
 if public.nucleo_finance_snapshot('10000000-0000-4000-8000-000000000211','','all',1,null,'')->>'access' is distinct from 'mine' then raise exception 'admin access not delegated';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000211',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000211'; did uuid:=current_setting('nucleo.test.finance_deal')::uuid; rid uuid; eid uuid; ss jsonb; dt jsonb; aid uuid; recv uuid:='60000000-0000-4000-8000-000000000251'; pay uuid:='60000000-0000-4000-8000-000000000252'; day_now date:=timezone('America/Sao_Paulo',now())::date;
begin
 perform public.nucleo_finance_access_set(org,'20000000-0000-4000-8000-000000000215','manage');
 perform public.nucleo_finance_access_set(org,'20000000-0000-4000-8000-000000000212','view');
 perform public.nucleo_finance_access_set(org,'20000000-0000-4000-8000-000000000216','view');
 begin perform public.nucleo_finance_access_set(org,'20000000-0000-4000-8000-000000000212','manage');raise exception 'manager global rights';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_finance_rule_create(org,'Too much','sale','internal',600,0,0,6000,5000,0,0,0);raise exception 'over-allocation rule accepted';exception when check_violation then null;end;
 rid:=public.nucleo_finance_rule_create(org,'Rule original','sale','internal',600,1000,500,2000,3500,0,0,0);
 perform set_config('nucleo.test.finance_rule',rid::text,true);
 begin perform public.nucleo_finance_approve(org,did,1,rid,2400000,jsonb_build_object('seller','20000000-0000-4000-8000-000000000213'));raise exception 'missing recipient accepted';exception when invalid_parameter_value then null;end;
 eid:=public.nucleo_finance_approve(org,did,1,rid,2400000,jsonb_build_object('seller','20000000-0000-4000-8000-000000000213','captor','20000000-0000-4000-8000-000000000214'));
 perform set_config('nucleo.test.finance_entry',eid::text,true);
 dt:=public.nucleo_finance_detail(org,did)->'entry';
 if (dt->>'gross')::bigint<>2400000 or (dt->>'tax')::bigint<>240000 or (dt->>'expense')::bigint<>120000 or (dt->>'allocated')::bigint<>1122000 or (dt->>'company')::bigint<>918000 then raise exception 'incorrect finance split %',dt;end if;
 select (j.value->>'id')::uuid into aid from jsonb_array_elements(dt->'allocations') as j(value) where j.value->>'participant_role'='seller';
 perform set_config('nucleo.test.finance_alloc',aid::text,true);
 begin perform public.nucleo_finance_approve(org,did,1,rid,2400000,jsonb_build_object('seller','20000000-0000-4000-8000-000000000213','captor','20000000-0000-4000-8000-000000000214'));raise exception 'duplicate approval';exception when invalid_parameter_value then null;end;
 perform public.nucleo_finance_rule_archive(org,rid);
 perform public.nucleo_finance_rule_create(org,'Rule new','sale','internal',500,0,0,1000,1000,0,0,0);
 if (public.nucleo_finance_detail(org,did)->'entry'->>'company')::bigint<>918000 then raise exception 'historic commission recalculated';end if;
 begin perform public.nucleo_deal_mutate(org,did,1,'reopen',null,null,null,null,'Correction',null);raise exception 'approved deal reopened';exception when invalid_parameter_value then null;end;
 perform public.nucleo_finance_movement(org,eid,recv,'receipt',null,1200000,day_now,'Partial receipt');
 perform public.nucleo_finance_movement(org,eid,recv,'receipt',null,1200000,day_now,'Partial receipt');
 perform public.nucleo_finance_movement(org,eid,pay,'payment',aid,200000,day_now,'Partial payout');
 begin perform public.nucleo_finance_movement(org,eid,'60000000-0000-4000-8000-000000000253','payment',aid,208001,day_now,'Overpay');raise exception 'overpayment accepted';exception when invalid_parameter_value then null;end;
 begin perform public.nucleo_finance_void(org,eid,'Incorrect');raise exception 'void with active receipts';exception when invalid_parameter_value then null;end;
 ss:=public.nucleo_finance_snapshot(org,'organization','all',1,date_trunc('month',day_now::timestamp)::date,'');
 if (ss->'metrics'->>'vgv')::bigint<>40000000 or (ss->'metrics'->>'receivable')::bigint<>1200000 or (ss->'metrics'->>'payable')::bigint<>922000 or (ss->'metrics'->>'paid')::bigint<>200000 then raise exception 'aggregate or idempotence incorrect %',ss;end if;
 if (public.nucleo_finance_snapshot(org,'organization','all',1,'2000-01-01','')->'metrics'->>'gross')::bigint<>0 then raise exception 'month filter failed';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000213',true);
do $$ declare ss jsonb;begin
 ss:=public.nucleo_finance_snapshot('10000000-0000-4000-8000-000000000211','mine','all',1,null,'');
 if (ss->'metrics'->>'allocated')::bigint<>408000 or (ss->'metrics'->>'paid')::bigint<>200000 or ss::text like '%714000%' or ss::text like '%2400000%' or (ss->'metrics') ? 'company' then raise exception 'personal financial disclosure incorrect %',ss;end if;
 begin perform public.nucleo_finance_detail('10000000-0000-4000-8000-000000000211',current_setting('nucleo.test.finance_deal')::uuid);raise exception 'agent finance detail';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000212',true);
do $$ declare ss jsonb;begin
 ss:=public.nucleo_finance_snapshot('10000000-0000-4000-8000-000000000211','team','all',1,null,'');
 if (ss->'metrics'->>'allocated')::bigint<>408000 or ss::text like '%714000%' then raise exception 'manager team finance leak %',ss;end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000216',true);
do $$ declare ss jsonb;begin
 ss:=public.nucleo_finance_snapshot('10000000-0000-4000-8000-000000000211','team','all',1,null,'');
 if (ss->'metrics'->>'allocated')::bigint<>714000 or ss::text like '%Team A listing%' or ss::text like '%408000%' then raise exception 'manager B finance scope or property leak %',ss;end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000217',true);
do $$ begin
 begin perform public.nucleo_finance_snapshot('10000000-0000-4000-8000-000000000211','organization','all',1,null,'');raise exception 'tenant breach';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000215',true);
do $$ declare org uuid:='10000000-0000-4000-8000-000000000211';begin
 if public.nucleo_finance_snapshot(org,'organization','all',1,null,'')->>'access' is distinct from 'manage' then raise exception 'delegation failed';end if;
 perform public.nucleo_finance_reverse(org,'60000000-0000-4000-8000-000000000251','Receipt correction');
 perform public.nucleo_finance_reverse(org,'60000000-0000-4000-8000-000000000252','Payment correction');
 perform public.nucleo_finance_void(org,current_setting('nucleo.test.finance_entry')::uuid,'Approval correction');
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000211',true);
select public.nucleo_finance_access_set('10000000-0000-4000-8000-000000000211','20000000-0000-4000-8000-000000000215','none');
select public.nucleo_deal_mutate('10000000-0000-4000-8000-000000000211',current_setting('nucleo.test.finance_deal')::uuid,1,'reopen',null,null,null,null,'Correct deal',null);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000215',true);
do $$ begin
 begin perform public.nucleo_finance_snapshot('10000000-0000-4000-8000-000000000211','organization','all',1,null,'');raise exception 'revocation failed';exception when insufficient_privilege then null;end;
 if has_table_privilege(current_user,'nucleo.finance_entries','SELECT') or has_table_privilege(current_user,'nucleo.finance_movements','INSERT') then raise exception 'direct finance table access';end if;
end $$;
reset role;
do $$ begin
 if (select count(*) from nucleo.finance_movements x where x.entry_id=current_setting('nucleo.test.finance_entry')::uuid and x.reversed_at is not null)<>2 then raise exception 'movement history missing';end if;
 if not exists(select 1 from nucleo.finance_entries e where e.id=current_setting('nucleo.test.finance_entry')::uuid and e.state='voided' and e.company_cents=918000) then raise exception 'historic approval missing';end if;
end $$;
set local role anon;
do $$ begin
 if has_function_privilege(current_user,'public.nucleo_finance_snapshot(uuid,text,text,int,date,text)','EXECUTE') then raise exception 'anonymous finance access';end if;
end $$;
reset role;
rollback;
select 'PASS: finance delegation, fixed approval, cent calculation, partial movements, reversals, team and tenant isolation' as result;
