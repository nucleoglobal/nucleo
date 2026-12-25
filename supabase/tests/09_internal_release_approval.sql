begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000081','owner@example.test',now()),
('00000000-0000-4000-8000-000000000082','agent@example.test',now()),
('00000000-0000-4000-8000-000000000083','reviewer@example.test',now());
insert into nucleo.platform_reviewers(user_id) values('00000000-0000-4000-8000-000000000083');
insert into nucleo.organizations(id,public_name,kind,state,created_by) values('10000000-0000-4000-8000-000000000081','Agency','company','pending','00000000-0000-4000-8000-000000000081');
insert into nucleo.organization_memberships(id,organization_id,user_id,role_key) values
('20000000-0000-4000-8000-000000000081','10000000-0000-4000-8000-000000000081','00000000-0000-4000-8000-000000000081','owner'),
('20000000-0000-4000-8000-000000000082','10000000-0000-4000-8000-000000000081','00000000-0000-4000-8000-000000000082','agent');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000081',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000081'; v uuid;
begin
 v:=public.nucleo_submit_verification(org,'010-J','PR','12345678000190');
 perform public.nucleo_panel_set_permission(org,'20000000-0000-4000-8000-000000000082','listing.publish','own');
 perform public.nucleo_panel_set_policy(org,'listing.publish','agent','required');
 perform set_config('nucleo.test.internal_v',v::text,true);
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000083',true);
select set_config('request.jwt.claim.aal','aal2',true);
select public.nucleo_review_verification(current_setting('nucleo.test.internal_v')::uuid,'verified','Fixture source','Synthetic test');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000082',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$
declare l uuid; req uuid;
begin
 l:=public.nucleo_panel_create_draft('10000000-0000-4000-8000-000000000081','house','sale','Agent house',10000);
 perform public.nucleo_save_listing_intake(l,0,'{"street":"Rua Teste","street_number":"10","neighborhood":"Centro","city":"Curitiba","uf":"PR"}');
 if public.nucleo_request_release(l)<>'pending_internal' then raise exception 'approval bypass';end if;
 req:=(public.nucleo_release_status(l)->>'request_id')::uuid;
 begin perform public.nucleo_decide_release(req,true,'self');raise exception 'self approval';exception when insufficient_privilege then null;end;
 perform set_config('nucleo.test.internal_l',l::text,true);perform set_config('nucleo.test.internal_r',req::text,true);
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000081',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$
begin
 if public.nucleo_decide_release(current_setting('nucleo.test.internal_r')::uuid,true,'Internal approval')<>'ready' then raise exception 'internal approval failed';end if;
 perform public.nucleo_save_listing_intake(current_setting('nucleo.test.internal_l')::uuid,1,'{"street":"Rua Editada","street_number":"10","neighborhood":"Centro","city":"Curitiba","uf":"PR"}');
 if public.nucleo_release_status(current_setting('nucleo.test.internal_l')::uuid)->>'state'<>'stale' then raise exception 'stale release after content change';end if;
end $$;
reset role;
rollback;
select 'PASS: internal approval, self-approval denial and content revision invalidation' as result;
