begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000521','dir-owner@example.test',now()),
('00000000-0000-4000-8000-000000000522','dir-customer@example.test',now()),
('00000000-0000-4000-8000-000000000523','dir-other@example.test',now()),
('00000000-0000-4000-8000-000000000524','dir-founder@example.test',now()),
('00000000-0000-4000-8000-000000000525','dir-unanswered@example.test',now());
insert into nucleo.platform_owners(user_id) values('00000000-0000-4000-8000-000000000524');
set local role authenticated;
select set_config('request.jwt.claim.aal','aal1',true);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000521',true);
do $$ declare org uuid; m uuid; v uuid; l uuid;begin
 perform public.nucleo_complete_registration('Reputation Owner','company','Reputation Agency');
 select id into org from nucleo.organizations;
 select id into m from nucleo.organization_memberships where organization_id=org;
 perform set_config('nucleo.test.dir_org',org::text,true);
 perform set_config('nucleo.test.dir_member',m::text,true);
 v:=public.nucleo_submit_verification(org,'12343-J','PR','12345678000190');
 perform set_config('nucleo.test.dir_verification',v::text,true);
 l:=public.nucleo_panel_create_draft(org,'apartment','sale','Reputation property',45000000);
 perform public.nucleo_save_listing_intake(l,0,'{"street":"Rua Reputação","street_number":"43","complement":"Apto 1","postal_code":"80000000","neighborhood":"Centro","city":"Curitiba","uf":"PR"}');
 perform set_config('nucleo.test.dir_listing',l::text,true);
 perform public.nucleo_flow_scope_activate(org,null,0,'[{"name":"Imóvel próprio","purpose":"all","source":"Portal","region":"","category":"","start":0,"end":1440,"mode":"own","targets":[]}]');
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000524',true);
select set_config('request.jwt.claim.aal','aal2',true);
select public.nucleo_review_verification(current_setting('nucleo.test.dir_verification')::uuid,'verified','Fixture source','Test only');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000521',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$ declare l uuid:=current_setting('nucleo.test.dir_listing')::uuid;begin
 if public.nucleo_request_release(l)<>'ready' then raise exception 'fixture failed';end if;
 perform set_config('nucleo.test.dir_group',public.nucleo_public_catalog()->'items'->0->>'id',true);
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000522',true);
select public.nucleo_complete_registration('Customer Private Name','consumer',null);
-- Customer contact cannot select an agent, has consent, and remains unassigned.
do $$ declare org uuid:=current_setting('nucleo.test.dir_org')::uuid; l uuid;begin
 begin perform public.nucleo_directory_contact(org,'sale','555-1234',false);raise exception 'contact without consent';exception when insufficient_privilege then null;end;
 l:=public.nucleo_directory_contact(org,'sale','555-1234',true);
 if public.nucleo_directory_contact(org,'sale','555-1234',true)<>l then raise exception 'duplicate contact';end if;
 perform set_config('nucleo.test.dir_lead',l::text,true);
 begin perform public.nucleo_directory_assign(org,l,0,current_setting('nucleo.test.dir_member')::uuid);raise exception 'customer can assign';exception when insufficient_privilege then null;end;
end $$;
reset role;
insert into nucleo.profiles(user_id,display_name) values ('00000000-0000-4000-8000-000000000523','Directory Manager'),('00000000-0000-4000-8000-000000000525','Directory Agent');
insert into nucleo.organization_memberships(organization_id,user_id,role_key) values (current_setting('nucleo.test.dir_org')::uuid,'00000000-0000-4000-8000-000000000523','administrator'),(current_setting('nucleo.test.dir_org')::uuid,'00000000-0000-4000-8000-000000000525','agent');
select set_config('nucleo.test.dir_agent',(select id::text from nucleo.organization_memberships where user_id='00000000-0000-4000-8000-000000000525'),true);
do $$ begin
 if not exists(select 1 from nucleo.flow_leads l join nucleo.portal_contact_consents c on c.lead_id=l.id where l.id=current_setting('nucleo.test.dir_lead')::uuid and l.assigned_member is null and l.crm_responsible_member is null and l.listing_id is null and l.source='Diretório') then raise exception 'agency queue or consent missing';end if;
end $$;
set local role anon;
do $$ declare d jsonb; p jsonb;begin
 d:=public.nucleo_directory('company','Reputation Agency',1);
 if (d->>'total')::int<>1 or (d->'items'->0->>'properties')::int<>1 or (d->'items'->0->>'count')::int<>0 then raise exception 'directory listing missing %',d;end if;
 p:=public.nucleo_directory_portfolio(current_setting('nucleo.test.dir_org')::uuid,1);
 if (p->>'total')::int<>1 or p->'items'->0->>'matched_offer_id'<>current_setting('nucleo.test.dir_org') then raise exception 'portfolio missing';end if;
 if has_function_privilege(current_user,'public.nucleo_directory_contact(uuid,text,text,boolean)','EXECUTE') then raise exception 'anonymous write';end if;
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000525',true);
do $$ declare org uuid:=current_setting('nucleo.test.dir_org')::uuid;begin
 if (public.nucleo_crm_search(org,'all','direct','',null,1)->>'total')::int<>0 then raise exception 'unassigned lead leaked to agent';end if;
 begin perform public.nucleo_directory_assign(org,current_setting('nucleo.test.dir_lead')::uuid,0,current_setting('nucleo.test.dir_agent')::uuid);raise exception 'agent can assign';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000521',true);
do $$ declare org uuid:=current_setting('nucleo.test.dir_org')::uuid;begin
 if (public.nucleo_crm_search(org,'all','direct','',null,1)->>'total')::int<>1 then raise exception 'director queue missing';end if;
 if not exists(select 1 from jsonb_array_elements(public.nucleo_notifications(org,'all',1)->'items') x where x->>'notification_key'='directory-new:'||current_setting('nucleo.test.dir_lead')) then raise exception 'director notification missing';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000523',true);
do $$ declare org uuid:=current_setting('nucleo.test.dir_org')::uuid; l uuid:=current_setting('nucleo.test.dir_lead')::uuid;begin
 if (public.nucleo_crm_search(org,'all','direct','',null,1)->>'total')::int<>1 then raise exception 'administrator queue missing';end if;
 perform public.nucleo_directory_assign(org,l,0,current_setting('nucleo.test.dir_agent')::uuid);
 begin perform public.nucleo_directory_assign(org,l,0,current_setting('nucleo.test.dir_agent')::uuid);raise exception 'duplicate assignment';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000525',true);
do $$ declare org uuid:=current_setting('nucleo.test.dir_org')::uuid; l uuid:=current_setting('nucleo.test.dir_lead')::uuid;begin
 if (public.nucleo_crm_search(org,'mine','direct','',null,1)->>'total')::int<>1 then raise exception 'assigned agent lead missing';end if;
 perform public.nucleo_crm_update(org,l,1,'contacted','Directory contact',null,true);
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000522',true);
do $$ begin
 perform public.nucleo_reputation_submit(current_setting('nucleo.test.dir_lead')::uuid,null,5,'Ótimo atendimento');
 begin perform public.nucleo_reputation_submit(current_setting('nucleo.test.dir_lead')::uuid,current_setting('nucleo.test.dir_agent')::uuid,5,'Individual');raise exception 'directory rated employee';exception when insufficient_privilege then null;end;
end $$;
reset role;
-- Independent recipient: verified owner receives a direct lead with no manual distribution.
insert into auth.users(id,email,email_confirmed_at) values('00000000-0000-4000-8000-000000000526','dir-independent@example.test',now());
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000526',true);
select public.nucleo_complete_registration('Directory Independent','independent',null);
reset role;
update nucleo.organizations set state='active' where created_by='00000000-0000-4000-8000-000000000526';
insert into nucleo.professional_verifications(organization_id,submitted_by,creci_number,uf,registration_kind,state)
select id,created_by,'52526-F','PR','independent','verified' from nucleo.organizations where created_by='00000000-0000-4000-8000-000000000526';
select set_config('nucleo.test.dir_independent',(select id::text from nucleo.organizations where created_by='00000000-0000-4000-8000-000000000526'),true);
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000522',true);
select public.nucleo_directory_contact(current_setting('nucleo.test.dir_independent')::uuid,'sale','555-1234',true);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000526',true);
do $$ begin
 if (public.nucleo_crm_search(current_setting('nucleo.test.dir_independent')::uuid,'mine','direct','',null,1)->>'total')::int<>1 then raise exception 'independent lead missing';end if;
end $$;
reset role;
rollback;
