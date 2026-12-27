begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000211','external-deals-owner@example.test',now()),
('00000000-0000-4000-8000-000000000212','external-deals-manager-a@example.test',now()),
('00000000-0000-4000-8000-000000000213','external-deals-agent-a@example.test',now()),
('00000000-0000-4000-8000-000000000214','external-deals-agent-b@example.test',now()),
('00000000-0000-4000-8000-000000000215','external-deals-admin@example.test',now()),
('00000000-0000-4000-8000-000000000216','external-deals-manager-b@example.test',now()),
('00000000-0000-4000-8000-000000000217','external-deals-outsider@example.test',now());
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

select set_config('nucleo.test.external_inventory_count',(select count(*)::text from nucleo.listings where organization_id='10000000-0000-4000-8000-000000000211'),true);
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000213',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000211'; lead uuid:='30000000-0000-4000-8000-000000000211'; ext uuid:='60000000-0000-4000-8000-000000000241'; ext2 uuid:='60000000-0000-4000-8000-000000000242'; snap jsonb; internal_id uuid;
begin
 if public.nucleo_deal_create_external(org,lead,ext,'Apartamento Agua Verde',null,null) is distinct from ext then raise exception 'external creation failed';end if;
 if public.nucleo_deal_create_external(org,lead,ext,'Apartamento Agua Verde','','') is distinct from ext then raise exception 'retry failed';end if;
 snap:=public.nucleo_deal_detail(org,ext,1);
 if snap->>'property_origin' is distinct from 'external' or snap->>'reference_code' is not null or snap->>'external_partner' is not null then raise exception 'external fields incorrect';end if;
 if (public.nucleo_deal_search(org,'mine','all','Agua Verde',1)->>'total')::int<>1 then raise exception 'external search with null code failed';end if;
 begin perform public.nucleo_deal_create_external(org,lead,ext,'Different property',null,null);raise exception 'request overwrite';exception when invalid_parameter_value then null;end;
 begin perform public.nucleo_deal_create_external(org,lead,ext2,'   ',null,null);raise exception 'blank title accepted';exception when invalid_parameter_value then null;end;
 perform public.nucleo_deal_create_external(org,lead,ext2,'Apartamento Agua Verde','Partner agency','EXT-12');
 if (public.nucleo_deal_search(org,'mine','all','Partner agency',1)->>'total')::int<>1 then raise exception 'partner search failed';end if;
 if (public.nucleo_deal_search(org,'mine','all','EXT-12',1)->>'total')::int<>1 then raise exception 'external reference search failed';end if;
 internal_id:=public.nucleo_deal_create(org,lead,current_setting('nucleo.test.deals_code_a'));
 snap:=public.nucleo_deal_detail(org,internal_id,1);
 if snap->>'property_origin' is distinct from 'internal' or snap->>'reference_code' is null then raise exception 'internal regression';end if;
 perform public.nucleo_deal_mutate(org,ext,0,'proposal',null,null,null,30000000,'',null);
 perform public.nucleo_deal_mutate(org,ext,1,'close',null,null,null,30000000,'Confirmed external sale',timezone('America/Sao_Paulo',now())::date);
 snap:=public.nucleo_deal_detail(org,ext,1);
 if snap->>'state' is distinct from 'closed' or (snap->>'final_cents')::bigint<>30000000 then raise exception 'external close failed';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000214',true);
do $$ declare org uuid:='10000000-0000-4000-8000-000000000211';begin
 if (public.nucleo_deal_search(org,'all','all','',1)->>'total')::int<>0 then raise exception 'external other agent visibility';end if;
 begin perform public.nucleo_deal_create_external(org,'30000000-0000-4000-8000-000000000211','60000000-0000-4000-8000-000000000243','Unauthorized',null,null);raise exception 'other lead external creation';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000216',true);
do $$ begin
 begin perform public.nucleo_deal_detail('10000000-0000-4000-8000-000000000211','60000000-0000-4000-8000-000000000241',1);raise exception 'other team external read';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000217',true);
do $$ begin
 begin perform public.nucleo_deal_create_external('10000000-0000-4000-8000-000000000211','30000000-0000-4000-8000-000000000211','60000000-0000-4000-8000-000000000243','Unauthorized',null,null);raise exception 'cross tenant external creation';exception when insufficient_privilege then null;end;
end $$;
reset role;
do $$ begin
 if (select count(*) from nucleo.listings where organization_id='10000000-0000-4000-8000-000000000211')<>current_setting('nucleo.test.external_inventory_count')::int then raise exception 'external record created listing';end if;
 if exists(select 1 from nucleo.commercial_deals where property_origin='external' and listing_id is not null) then raise exception 'external linked to inventory';end if;
 if (select count(*) from nucleo.commercial_deal_events where deal_id='60000000-0000-4000-8000-000000000241' and event='created')<>1 then raise exception 'duplicate retry audit';end if;
end $$;
set local role anon;
do $$ begin
 if has_function_privilege(current_user,'public.nucleo_deal_create_external(uuid,uuid,uuid,text,text,text)','EXECUTE') then raise exception 'anonymous external create';end if;
end $$;
reset role;
rollback;
select 'PASS: external deals without code, retry, internal compatibility, closing, private inventory and scope isolation' as result;
