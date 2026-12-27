begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000181','shared-owner@example.test',now()),
('00000000-0000-4000-8000-000000000182','shared-agent@example.test',now()),
('00000000-0000-4000-8000-000000000183','shared-colleague@example.test',now()),
('00000000-0000-4000-8000-000000000184','shared-reviewer@example.test',now()),
('00000000-0000-4000-8000-000000000185','shared-outsider@example.test',now());
insert into nucleo.platform_reviewers(user_id) values('00000000-0000-4000-8000-000000000184');
insert into nucleo.organizations(id,public_name,kind,state,created_by) values
('10000000-0000-4000-8000-000000000181','Shared agency','company','pending','00000000-0000-4000-8000-000000000181'),
('10000000-0000-4000-8000-000000000185','Outside agency','company','pending','00000000-0000-4000-8000-000000000185');
insert into nucleo.organization_memberships(id,organization_id,user_id,role_key) values
('20000000-0000-4000-8000-000000000181','10000000-0000-4000-8000-000000000181','00000000-0000-4000-8000-000000000181','owner'),
('20000000-0000-4000-8000-000000000182','10000000-0000-4000-8000-000000000181','00000000-0000-4000-8000-000000000182','agent'),
('20000000-0000-4000-8000-000000000183','10000000-0000-4000-8000-000000000181','00000000-0000-4000-8000-000000000183','agent'),
('20000000-0000-4000-8000-000000000185','10000000-0000-4000-8000-000000000185','00000000-0000-4000-8000-000000000185','owner');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000181',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000181'; a uuid; b uuid; c uuid; own_draft uuid; v uuid; t uuid;
begin
 t:=(public.nucleo_structure_snapshot(org)->'teams'->0->>'id')::uuid;
 perform public.nucleo_structure_move(org,'20000000-0000-4000-8000-000000000182',t,null);
 perform public.nucleo_structure_move(org,'20000000-0000-4000-8000-000000000183',t,null);
 v:=public.nucleo_submit_verification(org,'181-J','PR','12345678000190');
 a:=public.nucleo_panel_create_draft(org,'apartment','sale','Shared colleague listing',40000000);
 b:=public.nucleo_panel_create_draft(org,'house','sale','Shared owner listing',60000000);
 c:=public.nucleo_panel_create_draft(org,'house','sale','Private draft',70000000);
 own_draft:=public.nucleo_panel_create_draft(org,'land','sale','Assigned draft',10000000);
 perform public.nucleo_save_listing_intake(a,0,'{"street":"Rua Privada","street_number":"12","complement":"Apto 22","postal_code":"80000000","neighborhood":"Água Verde","city":"Curitiba","uf":"PR","description":"Shared commercial description"}');
 perform public.nucleo_save_listing_intake(b,0,'{"street":"Rua Privada","street_number":"14","postal_code":"80000000","neighborhood":"Água Verde","city":"Curitiba","uf":"PR"}');
 perform public.nucleo_portfolio_change(a,0,'owner','{"owner_name":"Confidential owner","owner_email":"hidden@example.test"}','Private owner');
 perform public.nucleo_portfolio_change(a,1,'assignment','{"member_id":"20000000-0000-4000-8000-000000000183"}','Assign colleague');
 perform public.nucleo_portfolio_change(own_draft,0,'assignment','{"member_id":"20000000-0000-4000-8000-000000000182"}','Assign own draft');
 insert into storage.objects(bucket_id,name) values('nucleo-draft-photos',a::text||'/01');
 perform set_config('nucleo.test.shared_a',a::text,true);
 perform set_config('nucleo.test.shared_b',b::text,true);
 perform set_config('nucleo.test.shared_c',c::text,true);
 perform set_config('nucleo.test.shared_own',own_draft::text,true);
 perform set_config('nucleo.test.shared_v',v::text,true);
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000184',true);
select set_config('request.jwt.claim.aal','aal2',true);
select public.nucleo_review_verification(current_setting('nucleo.test.shared_v')::uuid,'verified','Fixture source','Test only');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000181',true);
select set_config('request.jwt.claim.aal','aal1',true);
select public.nucleo_request_release(current_setting('nucleo.test.shared_a')::uuid);
select public.nucleo_request_release(current_setting('nucleo.test.shared_b')::uuid);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000182',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000181'; a uuid:=current_setting('nucleo.test.shared_a')::uuid; c uuid:=current_setting('nucleo.test.shared_c')::uuid; x jsonb; item jsonb; detail jsonb;
begin
 x:=public.nucleo_shared_portfolio_search(org);
 if (x->>'total')::int<>3 then raise exception 'general visibility failed: %',x;end if;
 select value into item from jsonb_array_elements(x->'items') where value->>'id'=a::text;
 if item is null or item->>'private_access' is distinct from 'false' or item->>'can_edit' is distinct from 'false' or item->>'cover_slot' is not null or item->>'cover_photo' is null or item->>'publication_state' is distinct from 'published' then raise exception 'shared item permissions or cover failed: %',item;end if;
 if (public.nucleo_shared_portfolio_search(org,p_view=>'team')->>'total')::int<>2 then raise exception 'team view failed';end if;
 if (public.nucleo_shared_portfolio_search(org,p_view=>'mine')->>'total')::int<>1 then raise exception 'own view failed';end if;
 if (public.nucleo_shared_portfolio_search(org,p_query=>item->>'reference_code')->>'total')::int<>1 then raise exception 'shared reference search failed';end if;
 detail:=public.nucleo_shared_listing_detail(a);
 if detail is null or detail->>'description' is distinct from 'Shared commercial description' or detail->'photos'->>0 is distinct from item->>'cover_photo' then raise exception 'shared details missing';end if;
 if detail::text like '%Rua Privada%' or detail::text like '%hidden@example.test%' or detail::text like '%Confidential owner%' or detail ?| array['street','street_number','complement','postal_code','owner','terms','authorization','commission_bps','object_name','events'] then raise exception 'private detail leaked';end if;
 if public.nucleo_shared_listing_detail(c) is not null then raise exception 'private draft shared';end if;
 begin perform public.nucleo_listing_intake(a);raise exception 'private intake bypass';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_portfolio_detail(a);raise exception 'private management bypass';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_photo_order(a);raise exception 'private photos bypass';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_panel_change_price(a,1,45000000,'Forbidden edit');raise exception 'shared reading allowed mutation';exception when insufficient_privilege then null;end;
 if exists(select 1 from nucleo.listings where id=a) then raise exception 'direct table read bypass';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000185',true);
do $$ begin
 begin perform public.nucleo_shared_portfolio_search('10000000-0000-4000-8000-000000000181');raise exception 'foreign portfolio access';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_shared_listing_detail(current_setting('nucleo.test.shared_a')::uuid);raise exception 'foreign detail access';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000184',true);
select set_config('request.jwt.claim.aal','aal2',true);
select public.nucleo_control_moderate_listing(current_setting('nucleo.test.shared_a')::uuid,'Fixture moderation');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000182',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$ begin
 if public.nucleo_shared_listing_detail(current_setting('nucleo.test.shared_a')::uuid) is not null then raise exception 'moderated detail shared';end if;
 if (public.nucleo_shared_portfolio_search('10000000-0000-4000-8000-000000000181')->>'total')::int<>2 then raise exception 'moderated listing shared';end if;
end $$;
reset role;
update nucleo.organization_memberships set state='revoked',revoked_at=now() where id='20000000-0000-4000-8000-000000000182';
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000182',true);
do $$ begin
 begin perform public.nucleo_shared_portfolio_search('10000000-0000-4000-8000-000000000181');raise exception 'revoked membership retained portfolio';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_shared_listing_detail(current_setting('nucleo.test.shared_b')::uuid);raise exception 'revoked membership retained detail';exception when insufficient_privilege then null;end;
end $$;
reset role;
set local role anon;
do $$ begin
 if has_function_privilege(current_user,'public.nucleo_shared_portfolio_search(uuid,text,text,text,text,uuid,bigint,bigint,integer,text)','EXECUTE') or has_function_privilege(current_user,'public.nucleo_shared_listing_detail(uuid)','EXECUTE') then raise exception 'anonymous shared portfolio access';end if;
end $$;
reset role;
rollback;
select 'PASS: shared inventory, team and own views, private fields, mutation denial, moderation and tenant isolation' as result;
