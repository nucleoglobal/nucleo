-- Dedicated platform identities and mandatory AAL2 for privileged operations.
begin;
create table nucleo.platform_owners (
 user_id uuid primary key references auth.users(id),
 enabled boolean not null default true,
 created_at timestamptz not null default now()
);
alter table nucleo.platform_owners enable row level security;
revoke all on nucleo.platform_owners from public,anon,authenticated;
create table nucleo.control_access_events (
 id uuid primary key default gen_random_uuid(),
 subject_id uuid not null references auth.users(id),
 actor_id uuid references auth.users(id),
 operation text not null,
 occurred_at timestamptz not null default now()
);
alter table nucleo.control_access_events enable row level security;
revoke all on nucleo.control_access_events from public,anon,authenticated;

create function nucleo.control_role()
returns text language sql stable security definer set search_path=pg_catalog,nucleo
as $$
 select case when exists(select 1 from nucleo.platform_owners p where p.user_id=u.id and p.enabled) then 'founder'
             when exists(select 1 from nucleo.platform_reviewers p where p.user_id=u.id and p.enabled) then 'reviewer'
             else null end
 from auth.users u where u.id=auth.uid() and u.email_confirmed_at is not null
 and not exists(select 1 from nucleo.account_registrations a where a.user_id=u.id)
 and not exists(select 1 from nucleo.organization_memberships m where m.user_id=u.id);
$$;
create function public.nucleo_control_identity()
returns jsonb language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select jsonb_build_object('role',nucleo.control_role(),'aal',coalesce(auth.jwt()->>'aal','aal1')); $$;
-- Existing reviewer operations now require actual elevated authentication.
create or replace function nucleo.is_platform_reviewer()
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select coalesce(nucleo.control_role() in ('founder','reviewer') and auth.jwt()->>'aal'='aal2',false); $$;
create function nucleo.is_control_founder()
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select coalesce(nucleo.control_role()='founder' and auth.jwt()->>'aal'='aal2',false); $$;
create function nucleo.reject_control_identity_in_portal()
returns trigger language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
begin
 if exists(select 1 from nucleo.platform_owners where user_id=new.user_id and enabled)
 or exists(select 1 from nucleo.platform_reviewers where user_id=new.user_id and enabled) then
  raise exception 'dedicated administrative identity' using errcode='42501';
 end if;
 return new;
end $$;
create trigger reject_control_profile before insert on nucleo.account_registrations for each row execute function nucleo.reject_control_identity_in_portal();
create trigger reject_control_membership before insert or update of user_id on nucleo.organization_memberships for each row execute function nucleo.reject_control_identity_in_portal();

-- Founder permissions are separate from the reviewer role. This read model
-- is deliberately aggregated and does not expose lead/client documents.
create function public.nucleo_control_overview()
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
begin
 if not nucleo.is_control_founder() then raise exception 'control unavailable' using errcode='42501';end if;
 return jsonb_build_object(
 'counts',jsonb_build_object(
 'organizations',(select count(*) from nucleo.organizations),
 'companies',(select count(*) from nucleo.organizations where kind='company'),
 'independent',(select count(*) from nucleo.organizations where kind='independent'),
 'accounts',(select count(*) from nucleo.account_registrations),
 'active_organizations',(select count(*) from nucleo.organizations where state='active'),
 'drafts',(select count(*) from nucleo.listings),
 'ready',(select count(*) from nucleo.release_requests r where r.state='ready' and nucleo.release_is_current(r)),
 'pending_credentials',(select count(*) from nucleo.professional_verifications where state='pending'),
 'pending_internal',(select count(*) from nucleo.release_requests r where r.state='pending_internal' and nucleo.release_is_current(r))),
 'organizations',(select coalesce(jsonb_agg(to_jsonb(x) order by x.created_at desc),'[]'::jsonb) from
 (select o.id,o.public_name as name,o.kind,o.state,o.created_at,
 (select count(*) from nucleo.organization_memberships m where m.organization_id=o.id and m.state='active') as members,
 (select count(*) from nucleo.listings l where l.organization_id=o.id) as drafts,
 exists(select 1 from nucleo.professional_verifications v where v.organization_id=o.id and v.state='verified') as verified
 from nucleo.organizations o order by o.created_at desc limit 100) x),
 'staff',(select coalesce(jsonb_agg(to_jsonb(x) order by x.created_at desc),'[]'::jsonb) from
 (select user_id,role,enabled,created_at from
 (select user_id,'founder' as role,enabled,created_at from nucleo.platform_owners
 union all select user_id,'reviewer',enabled,created_at from nucleo.platform_reviewers) s
 order by created_at desc limit 100) x),
 'audit',(select coalesce(jsonb_agg(to_jsonb(x) order by x.occurred_at desc),'[]'::jsonb) from
 (select e.decision as operation,o.public_name as organization,e.occurred_at
 from nucleo.verification_events e join nucleo.professional_verifications p on p.id=e.verification_id
 join nucleo.organizations o on o.id=p.organization_id

 order by e.occurred_at desc limit 100) x)
 );
end $$;
revoke all on function nucleo.control_role(),nucleo.is_control_founder(),nucleo.reject_control_identity_in_portal() from public,anon,authenticated;
revoke all on function public.nucleo_control_identity(),public.nucleo_control_overview() from public,anon,authenticated;
grant execute on function public.nucleo_control_identity(),public.nucleo_control_overview() to authenticated;
commit;
