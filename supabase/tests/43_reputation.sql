begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000431','rep-owner@example.test',now()),
('00000000-0000-4000-8000-000000000432','rep-customer@example.test',now()),
('00000000-0000-4000-8000-000000000433','rep-other@example.test',now()),
('00000000-0000-4000-8000-000000000434','rep-founder@example.test',now()),
('00000000-0000-4000-8000-000000000435','rep-unanswered@example.test',now());
insert into nucleo.platform_owners(user_id) values('00000000-0000-4000-8000-000000000434');
set local role authenticated;
select set_config('request.jwt.claim.aal','aal1',true);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000431',true);
do $$ declare org uuid; m uuid; v uuid; l uuid;begin
 perform public.nucleo_complete_registration('Reputation Owner','company','Reputation Agency');
 select id into org from nucleo.organizations;
 select id into m from nucleo.organization_memberships where organization_id=org;
 perform set_config('nucleo.test.rep_org',org::text,true);
 perform set_config('nucleo.test.rep_member',m::text,true);
 v:=public.nucleo_submit_verification(org,'12343-J','PR','12345678000190');
 perform set_config('nucleo.test.rep_verification',v::text,true);
 l:=public.nucleo_panel_create_draft(org,'apartment','sale','Reputation property',45000000);
 perform public.nucleo_save_listing_intake(l,0,'{"street":"Rua Reputação","street_number":"43","complement":"Apto 1","postal_code":"80000000","neighborhood":"Centro","city":"Curitiba","uf":"PR"}');
 perform set_config('nucleo.test.rep_listing',l::text,true);
 perform public.nucleo_flow_scope_activate(org,null,0,'[{"name":"Imóvel próprio","purpose":"all","source":"Portal","region":"","category":"","start":0,"end":1440,"mode":"own","targets":[]}]');
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000434',true);
select set_config('request.jwt.claim.aal','aal2',true);
select public.nucleo_review_verification(current_setting('nucleo.test.rep_verification')::uuid,'verified','Fixture source','Test only');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000431',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$ declare l uuid:=current_setting('nucleo.test.rep_listing')::uuid;begin
 if public.nucleo_request_release(l)<>'ready' then raise exception 'fixture failed';end if;
 perform set_config('nucleo.test.rep_group',public.nucleo_public_catalog()->'items'->0->>'id',true);
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000432',true);
select public.nucleo_complete_registration('Customer Private Name','consumer',null);
do $$ declare l uuid;begin
 l:=public.nucleo_crm_portal_interest(current_setting('nucleo.test.rep_group')::uuid,current_setting('nucleo.test.rep_org')::uuid,'sale','private@example.test',true);
 perform set_config('nucleo.test.rep_lead',l::text,true);
 begin perform public.nucleo_reputation_submit(l,null,5,'Too early');raise exception 'early feedback accepted';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000435',true);
select public.nucleo_complete_registration('No response customer','consumer',null);
select set_config('nucleo.test.rep_unanswered',public.nucleo_crm_portal_interest(current_setting('nucleo.test.rep_group')::uuid,current_setting('nucleo.test.rep_org')::uuid,'sale','test@example.test',true)::text,true);
reset role;
update nucleo.flow_leads set created_at=now()-interval '25 hours' where id=current_setting('nucleo.test.rep_unanswered')::uuid;
set local role authenticated;
do $$ declare l uuid:=current_setting('nucleo.test.rep_unanswered')::uuid;begin
 perform public.nucleo_reputation_submit(l,null,1,'Não recebi retorno.');
 begin perform public.nucleo_reputation_submit(l,current_setting('nucleo.test.rep_member')::uuid,1,'Não recebi retorno.');raise exception 'uncontacted professional reviewed';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000431',true);
do $$ declare org uuid:=current_setting('nucleo.test.rep_org')::uuid;l uuid:=current_setting('nucleo.test.rep_lead')::uuid; self_lead uuid;begin
 perform public.nucleo_crm_update(org,l,0,'contacted','Contact registered',null,true);
 perform public.nucleo_crm_create_own(org,'30000000-0000-4000-8000-000000000431','Own CRM lead','private@example.test','sale');
 self_lead:=public.nucleo_crm_portal_interest(current_setting('nucleo.test.rep_group')::uuid,org,'sale','owner@example.test',true);
 perform public.nucleo_crm_update(org,self_lead,0,'contacted','Self contact',null,true);
 begin perform public.nucleo_reputation_submit(self_lead,null,5,'Self review');raise exception 'staff rated own agency';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_reputation_submit('30000000-0000-4000-8000-000000000431',null,5,'Manual lead');raise exception 'manual lead eligible';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000433',true);
select public.nucleo_complete_registration('Other Client','consumer',null);
do $$ begin
 begin perform public.nucleo_reputation_submit(current_setting('nucleo.test.rep_lead')::uuid,null,5,'Foreign lead');raise exception 'foreign lead reviewed';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_reputation_professional(current_setting('nucleo.test.rep_org')::uuid,1);raise exception 'tenant data leaked';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000432',true);
do $$ declare l uuid:=current_setting('nucleo.test.rep_lead')::uuid; m uuid:=current_setting('nucleo.test.rep_member')::uuid; r uuid; p uuid;begin
 if (public.nucleo_reputation_mine(1)->>'available_total')::int<>2 then raise exception 'eligible targets missing';end if;
 begin perform public.nucleo_reputation_submit(l,null,5,'private@example.test');raise exception 'personal contact published';exception when invalid_parameter_value then null;end;
 begin perform public.nucleo_reputation_submit(l,'20000000-0000-4000-8000-000000000432',5,'Fake broker');raise exception 'wrong broker accepted';exception when insufficient_privilege then null;end;
 r:=public.nucleo_reputation_submit(l,null,5,'Atendimento rápido.');
 p:=public.nucleo_reputation_submit(l,m,4,'Excelente profissional.');
 perform set_config('nucleo.test.rep_review',r::text,true);
 perform set_config('nucleo.test.rep_pro',p::text,true);
 begin perform public.nucleo_reputation_submit(l,null,1,'Duplicate');raise exception 'duplicate review accepted';exception when unique_violation then null;end;
 if (public.nucleo_reputation_summary(array[current_setting('nucleo.test.rep_org')::uuid])->0->>'count')::int<>0 then raise exception 'pending review counted';end if;
 begin perform public.nucleo_control_reputation('all','',1);raise exception 'customer moderation access';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000434',true);
do $$ begin
 begin perform public.nucleo_control_reputation_moderate(current_setting('nucleo.test.rep_review')::uuid,'publish','Checked');raise exception 'founder without MFA moderated';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.aal','aal2',true);
do $$ declare r uuid:=current_setting('nucleo.test.rep_review')::uuid;begin
 if (public.nucleo_control_reputation('pending','Reputation Agency',1)->>'total')::int<>3 then raise exception 'pending queue incomplete';end if;
 perform public.nucleo_control_reputation_moderate(r,'publish','Reviewed comment');
 perform public.nucleo_control_reputation_moderate(current_setting('nucleo.test.rep_pro')::uuid,'publish','Reviewed professional comment');
end $$;
reset role;
set local role anon;
do $$ declare org uuid:=current_setting('nucleo.test.rep_org')::uuid;p jsonb;begin
 p:=public.nucleo_reputation_public(org,null,1);
 if (p->>'count')::int<>1 or (p->>'average')::numeric<>5 or p->'distribution'->>'5'<>'1' or jsonb_array_length(p->'professionals')<>1 then raise exception 'published reputation wrong: %',p;end if;
 if p::text like '%Customer Private Name%' or p::text like '%private@example.test%' or p->'reviews'->0 ? 'author_id' then raise exception 'customer identity exposed';end if;
 if (public.nucleo_reputation_public(org,current_setting('nucleo.test.rep_member')::uuid,1)->>'average')::numeric<>4 then raise exception 'broker rating wrong';end if;
 if has_function_privilege(current_user,'public.nucleo_reputation_submit(uuid,uuid,integer,text)','EXECUTE') then raise exception 'anonymous write';end if;
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000431',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$ declare r uuid:=current_setting('nucleo.test.rep_review')::uuid; org uuid:=current_setting('nucleo.test.rep_org')::uuid;begin
 perform public.nucleo_reputation_reply(r,'Obrigado pelo retorno.');
 begin perform public.nucleo_reputation_reply(r,'Duplicate response');raise exception 'second response accepted';exception when insufficient_privilege then null;end;
 if public.nucleo_reputation_public(org,null,1)->'reviews'->0->'response' is distinct from 'null'::jsonb then raise exception 'unmoderated response exposed';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000433',true);
do $$ declare r uuid:=current_setting('nucleo.test.rep_review')::uuid;begin
 perform public.nucleo_reputation_report(r,'other');
 perform public.nucleo_reputation_report(r,'fraud');
 begin perform public.nucleo_reputation_reply(r,'Unauthorized');raise exception 'foreign response accepted';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000434',true);
select set_config('request.jwt.claim.aal','aal2',true);
do $$ declare r uuid:=current_setting('nucleo.test.rep_review')::uuid; org uuid:=current_setting('nucleo.test.rep_org')::uuid;begin
 if (public.nucleo_control_reputation('reported','',1)->'items'->0->>'reports')::int<>1 then raise exception 'duplicate reports';end if;
 perform public.nucleo_control_reputation_moderate(r,'publish_response','Response reviewed');
 if public.nucleo_reputation_public(org,null,1)->'reviews'->0->>'response'<>'Obrigado pelo retorno.' then raise exception 'reply not published';end if;
 perform public.nucleo_control_reputation_moderate(r,'resolve_reports','No policy violation');
 if (public.nucleo_control_reputation('reported','',1)->>'total')::int<>0 then raise exception 'report not resolved';end if;
 perform public.nucleo_control_reputation_moderate(r,'hide','Policy review');
 if (public.nucleo_reputation_summary(array[org])->0->>'count')::int<>0 then raise exception 'hidden review still counted';end if;
 perform public.nucleo_control_reputation_moderate(r,'publish','Restored after review');
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000432',true);
select set_config('request.jwt.claim.aal','aal1',true);
select public.nucleo_reputation_withdraw(current_setting('nucleo.test.rep_review')::uuid);
do $$ begin
 if (public.nucleo_reputation_summary(array[current_setting('nucleo.test.rep_org')::uuid])->0->>'count')::int<>0 then raise exception 'withdrawn rating still counted';end if;
end $$;
reset role;
do $$ begin
 if (select count(*) from nucleo.reputation_audit where review_id=current_setting('nucleo.test.rep_review')::uuid)<7 then raise exception 'incomplete audit';end if;
end $$;
rollback;
select 'PASS: portal interaction eligibility, no-response review, broker attribution, duplicate and self-review protection, private identity, moderated scores, response, reporting and withdrawal' result;
