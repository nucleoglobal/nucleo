begin;
insert into auth.users(id,email) values
 ('00000000-0000-4000-8000-000000000011','org-a-owner@example.invalid'),
 ('00000000-0000-4000-8000-000000000012','org-b-owner@example.invalid'),
 ('00000000-0000-4000-8000-000000000013','org-a-agent@example.invalid');
insert into nucleo.organizations(id,public_name,kind,state,created_by) values
 ('10000000-0000-4000-8000-000000000011','Agencia A','company','active','00000000-0000-4000-8000-000000000011'),
 ('10000000-0000-4000-8000-000000000012','Agencia B','company','active','00000000-0000-4000-8000-000000000012');
insert into nucleo.organization_memberships(id,organization_id,user_id,role_key) values
 ('20000000-0000-4000-8000-000000000011','10000000-0000-4000-8000-000000000011','00000000-0000-4000-8000-000000000011','owner'),
 ('20000000-0000-4000-8000-000000000012','10000000-0000-4000-8000-000000000012','00000000-0000-4000-8000-000000000012','owner'),
 ('20000000-0000-4000-8000-000000000013','10000000-0000-4000-8000-000000000011','00000000-0000-4000-8000-000000000013','agent');

set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000013',true);
do $$
begin
 if not exists(select 1 from nucleo.get_listing_action_policy('10000000-0000-4000-8000-000000000011','listing.publish') where effective_scope='none' and approval_mode='denied') then raise exception 'agent publishes by default'; end if;
 if not exists(select 1 from nucleo.get_listing_action_policy('10000000-0000-4000-8000-000000000012','listing.edit_content') where effective_scope='none') then raise exception 'cross-tenant lookup granted'; end if;
 begin
   perform nucleo.set_member_permission('10000000-0000-4000-8000-000000000011','20000000-0000-4000-8000-000000000013','listing.publish','organization');
   raise exception 'agent granted own permission';
 exception when insufficient_privilege then null;
 end;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000011',true);
do $$
begin
 perform nucleo.set_member_permission('10000000-0000-4000-8000-000000000011','20000000-0000-4000-8000-000000000013','listing.publish','assigned');
 perform nucleo.set_approval_policy('10000000-0000-4000-8000-000000000011','listing.publish','agent',null,'direct');
 perform nucleo.set_member_permission('10000000-0000-4000-8000-000000000011','20000000-0000-4000-8000-000000000013','listing.edit_price','own');
 begin
   perform nucleo.set_member_permission('10000000-0000-4000-8000-000000000012','20000000-0000-4000-8000-000000000012','listing.publish','organization');
   raise exception 'owner changed another org';
 exception when insufficient_privilege then null;
 end;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000013',true);
do $$
begin
 if not exists(select 1 from nucleo.get_listing_action_policy('10000000-0000-4000-8000-000000000011','listing.publish') where effective_scope='assigned' and approval_mode='direct') then raise exception 'direct publish policy failed'; end if;
 if not exists(select 1 from nucleo.get_listing_action_policy('10000000-0000-4000-8000-000000000011','listing.edit_price') where effective_scope='own' and approval_mode='required') then raise exception 'price approval default failed'; end if;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000011',true);
select nucleo.set_approval_policy('10000000-0000-4000-8000-000000000011','listing.publish',null,'20000000-0000-4000-8000-000000000013','required');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000013',true);
do $$
begin
 if not exists(select 1 from nucleo.get_listing_action_policy('10000000-0000-4000-8000-000000000011','listing.publish') where approval_mode='required') then raise exception 'member approval override failed'; end if;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000011',true);
do $$
declare role_id uuid;
begin
 role_id:=nucleo.create_custom_role('10000000-0000-4000-8000-000000000011','Publicador');
 perform nucleo.set_custom_role_permission('10000000-0000-4000-8000-000000000011',role_id,'listing.publish','team');
 perform nucleo.assign_custom_role('10000000-0000-4000-8000-000000000011','20000000-0000-4000-8000-000000000013',role_id);
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000013',true);
do $$
begin
 if not exists(select 1 from nucleo.get_listing_action_policy('10000000-0000-4000-8000-000000000011','listing.publish') where effective_scope='team' and approval_mode='required') then raise exception 'custom role failed'; end if;
 if not exists(select 1 from nucleo.get_listing_action_policy('10000000-0000-4000-8000-000000000011','listing.edit_price') where effective_scope='none') then raise exception 'old override retained after role change'; end if;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000011',true);
select nucleo.set_member_permission('10000000-0000-4000-8000-000000000011','20000000-0000-4000-8000-000000000013','listing.publish','none');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000013',true);
do $$
begin
 if not exists(select 1 from nucleo.get_listing_action_policy('10000000-0000-4000-8000-000000000011','listing.publish') where effective_scope='none' and approval_mode='denied') then raise exception 'deny override failed'; end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000011',true);
select nucleo.set_member_role('10000000-0000-4000-8000-000000000011','20000000-0000-4000-8000-000000000013','administrator');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000013',true);
do $$
begin
 if not nucleo.can_read_team('10000000-0000-4000-8000-000000000011') then raise exception 'administrator assignment failed'; end if;
 if not exists(select 1 from nucleo.get_listing_action_policy('10000000-0000-4000-8000-000000000011','listing.publish') where effective_scope='none') then raise exception 'old role permissions persisted'; end if;
 begin
   perform nucleo.set_member_role('10000000-0000-4000-8000-000000000011','20000000-0000-4000-8000-000000000011','agent');
   raise exception 'administrator demoted owner';
 exception when insufficient_privilege then null;
 end;
end $$;
reset role;
rollback;
select 'PASS: owner delegation, custom roles, approval policy precedence, explicit denial and tenant isolation' as result;
