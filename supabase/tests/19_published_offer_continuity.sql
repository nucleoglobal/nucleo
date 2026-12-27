begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000191','continuity-owner@example.test',now()),
('00000000-0000-4000-8000-000000000192','continuity-agent@example.test',now()),
('00000000-0000-4000-8000-000000000193','continuity-reviewer@example.test',now()),
('00000000-0000-4000-8000-000000000194','continuity-future@example.test',now());
insert into nucleo.platform_reviewers(user_id) values('00000000-0000-4000-8000-000000000193');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000191',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$
declare org uuid; l uuid; v uuid;
begin
 perform public.nucleo_complete_registration('Continuity owner','company','Continuity agency');
 select id into org from nucleo.organizations;
 l:=public.nucleo_panel_create_draft(org,'apartment','sale','Continuity listing',40000000);
 perform public.nucleo_save_listing_intake(l,0,'{"street":"Rua Continuidade","street_number":"12","complement":"Apto 22","postal_code":"80000000","neighborhood":"Água Verde","city":"Curitiba","uf":"PR","description":"Initial description"}');
 v:=public.nucleo_submit_verification(org,'191-J','PR','12345678000190');
 perform set_config('nucleo.test.continuity_org',org::text,true);
 perform set_config('nucleo.test.continuity_listing',l::text,true);
 perform set_config('nucleo.test.continuity_v',v::text,true);
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000193',true);
select set_config('request.jwt.claim.aal','aal2',true);
select public.nucleo_review_verification(current_setting('nucleo.test.continuity_v')::uuid,'verified','Fixture source','Test only');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000191',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$
declare org uuid:=current_setting('nucleo.test.continuity_org')::uuid; l uuid:=current_setting('nucleo.test.continuity_listing')::uuid; inv uuid;
begin
 if public.nucleo_request_release(l)<>'ready' then raise exception 'publication failed';end if;
 perform set_config('nucleo.test.continuity_r',public.nucleo_release_status(l)->>'request_id',true);
 perform set_config('nucleo.test.continuity_group',public.nucleo_public_catalog()->'items'->0->>'id',true);
 inv:=public.nucleo_invite_member(org,'continuity-agent@example.test','agent');
 perform set_config('nucleo.test.continuity_inv',inv::text,true);
 if public.nucleo_release_status(l)->>'state'<>'ready' then raise exception 'invitation unpublished existing offer';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000192',true);
do $$
declare org uuid:=current_setting('nucleo.test.continuity_org')::uuid; l uuid:=current_setting('nucleo.test.continuity_listing')::uuid; x jsonb;
begin
 perform public.nucleo_complete_registration('Continuity agent','consumer',null);
 perform public.nucleo_accept_invitation(current_setting('nucleo.test.continuity_inv')::uuid);
 x:=public.nucleo_shared_portfolio_search(org);
 if (x->>'total')::int<>1 or x->'items'->0->>'id' is distinct from l::text or x->'items'->0->>'private_access' is distinct from 'false' then raise exception 'new broker cannot read published company inventory: %',x;end if;
 if public.nucleo_shared_listing_detail(l)->>'description' is distinct from 'Initial description' then raise exception 'shared detail missing after acceptance';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000191',true);
do $$
declare org uuid:=current_setting('nucleo.test.continuity_org')::uuid; l uuid:=current_setting('nucleo.test.continuity_listing')::uuid; member_id uuid;
begin
 select id into member_id from nucleo.organization_memberships where organization_id=org and user_id='00000000-0000-4000-8000-000000000192';
 perform public.nucleo_panel_set_permission(org,member_id,'listing.publish','own');
 perform public.nucleo_panel_set_policy(org,'listing.publish','agent','required');
 perform public.nucleo_panel_change_price(l,1,42000000,'Authorized price');
 perform public.nucleo_save_listing_intake(l,1,'{"street":"Rua Continuidade","street_number":"12","complement":"Apto 22","postal_code":"80000000","neighborhood":"Água Verde","city":"Curitiba","uf":"PR","description":"Updated description"}');
 if public.nucleo_release_status(l)->>'state'<>'ready' or public.nucleo_release_status(l)->>'request_id' is distinct from current_setting('nucleo.test.continuity_r') then raise exception 'ready publication replaced or invalidated';end if;
end $$;
reset role;
set local role anon;
do $$
declare x jsonb; d jsonb;
begin
 x:=public.nucleo_public_catalog();
 if (x->>'total')::int<>1 or x->'items'->0->>'id' is distinct from current_setting('nucleo.test.continuity_group') or (x->'items'->0->>'price_cents')::bigint<>42000000 then raise exception 'public listing disappeared or price stale';end if;
 d:=public.nucleo_public_property(current_setting('nucleo.test.continuity_group')::uuid,'sale');
 if d->'offers'->0->>'description' is distinct from 'Updated description' then raise exception 'public content stale';end if;
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000192',true);
do $$
declare org uuid:=current_setting('nucleo.test.continuity_org')::uuid; l uuid;
begin
 l:=public.nucleo_panel_create_draft(org,'house','sale','Pending approval house',30000000);
 perform public.nucleo_save_listing_intake(l,0,'{"street":"Rua Continuidade","street_number":"14","neighborhood":"Água Verde","city":"Curitiba","uf":"PR"}');
 if public.nucleo_request_release(l)<>'pending_internal' then raise exception 'approval bypass';end if;
 perform set_config('nucleo.test.continuity_pending',l::text,true);
 perform set_config('nucleo.test.continuity_pending_r',public.nucleo_release_status(l)->>'request_id',true);
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000191',true);
do $$
declare org uuid:=current_setting('nucleo.test.continuity_org')::uuid; pending uuid:=current_setting('nucleo.test.continuity_pending')::uuid; l uuid:=current_setting('nucleo.test.continuity_listing')::uuid;
begin
 perform public.nucleo_invite_member(org,'continuity-future@example.test','agent');
 if public.nucleo_release_status(pending)->>'state'<>'stale' then raise exception 'pending approval no longer bound to permission snapshot';end if;
 if public.nucleo_decide_release(current_setting('nucleo.test.continuity_pending_r')::uuid,true,'Approval after policy revision')<>'stale' then raise exception 'stale pending decision became public';end if;
 if public.nucleo_release_status(l)->>'state'<>'ready' then raise exception 'confirmed publication invalidated by another invite';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000193',true);
select set_config('request.jwt.claim.aal','aal2',true);
select public.nucleo_control_moderate_listing(current_setting('nucleo.test.continuity_listing')::uuid,'Fixture moderation');
reset role;
set local role anon;
do $$ begin
 if (public.nucleo_public_catalog()->>'total')::int<>0 then raise exception 'moderation or pending approval bypass';end if;
end $$;
reset role;
rollback;
select 'PASS: published offers survive invitation and permission changes; pending approval, moderation and private access remain enforced' as result;
