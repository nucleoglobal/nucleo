-- Invitations are bound to the verified Auth email, not possession of a URL.
begin;
create table nucleo.team_invitations (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references nucleo.organizations(id),
 email text not null check (char_length(email) between 3 and 254 and email=lower(btrim(email))),
 role_key text not null check (role_key in ('administrator','manager','agent','assistant','finance')),
 invited_by uuid not null references auth.users(id),
 state text not null default 'pending' check(state in ('pending','accepted','revoked','expired')),
 created_at timestamptz not null default now(),
 expires_at timestamptz not null default now()+interval '7 days',
 accepted_by uuid references auth.users(id),
 accepted_at timestamptz,
 check ((state='accepted')=(accepted_by is not null and accepted_at is not null))
);
create unique index one_pending_invitation on nucleo.team_invitations(organization_id,email) where state='pending';
create index invitations_email_idx on nucleo.team_invitations(email,state,expires_at);
alter table nucleo.team_invitations enable row level security;
revoke all on nucleo.team_invitations from public,anon,authenticated;

create function public.nucleo_invite_member(p_org uuid,p_email text,p_role text)
returns uuid language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare address text:=lower(btrim(p_email)); new_id uuid;
begin
 if not nucleo.is_org_owner(p_org) or not exists(select 1 from nucleo.organizations where id=p_org and kind='company') then
  raise exception 'invitation unavailable' using errcode='42501';end if;
 if address is null or char_length(address)>254 or address !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' or p_role is null or p_role not in ('administrator','manager','agent','assistant','finance') then
  raise exception 'invalid invitation' using errcode='22023';end if;
 perform pg_advisory_xact_lock(hashtextextended(p_org::text,742));
 if exists(select 1 from nucleo.organization_memberships m join auth.users u on u.id=m.user_id where m.organization_id=p_org and lower(btrim(u.email))=address) then
  raise exception 'membership already exists' using errcode='22023';end if;
 update nucleo.team_invitations set state='expired' where organization_id=p_org and state='pending' and expires_at<=now();
 if (select count(*) from nucleo.team_invitations where organization_id=p_org and state='pending')>=100 then raise exception 'invitation limit' using errcode='22023';end if;
 insert into nucleo.team_invitations(organization_id,email,role_key,invited_by) values(p_org,address,p_role,auth.uid()) returning id into new_id;
 insert into nucleo.permission_change_events(organization_id,actor_id,operation,target_id,new_value) values(p_org,auth.uid(),'member_invited',new_id,p_role);
 return new_id;
end $$;
create function public.nucleo_org_invitations(p_org uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
begin
 if not nucleo.is_org_owner(p_org) then raise exception 'invitation unavailable' using errcode='42501';end if;
 return (select coalesce(jsonb_agg(to_jsonb(x) order by x.created_at desc),'[]'::jsonb) from
 (select id,email,role_key as role,case when state='pending' and expires_at<=now() then 'expired' else state end as state,created_at,expires_at
  from nucleo.team_invitations where organization_id=p_org order by created_at desc limit 100) x);
end $$;
create function public.nucleo_my_invitations()
returns jsonb language sql stable security definer set search_path=pg_catalog,nucleo
as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',i.id,'organization',o.public_name,'role',i.role_key,'expires_at',i.expires_at) order by i.created_at desc),'[]'::jsonb)
 from nucleo.team_invitations i join nucleo.organizations o on o.id=i.organization_id
 join auth.users u on u.id=auth.uid()
 where u.email_confirmed_at is not null and lower(btrim(u.email))=i.email and i.state='pending' and i.expires_at>now() and o.state in ('pending','active')
 and not exists(select 1 from nucleo.organization_memberships m where m.organization_id=i.organization_id and m.user_id=u.id);
$$;
create function public.nucleo_accept_invitation(p_id uuid)
returns uuid language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare inv nucleo.team_invitations%rowtype; subject uuid:=auth.uid(); address text; member_id uuid;
begin
 select lower(btrim(email)) into address from auth.users where id=subject and email_confirmed_at is not null;
 if address is null or not exists(select 1 from nucleo.account_registrations where user_id=subject) then raise exception 'verified account required' using errcode='42501';end if;
 select * into inv from nucleo.team_invitations where id=p_id and email=address and state='pending' and expires_at>now() for update;
 if not found or not exists(select 1 from nucleo.organizations where id=inv.organization_id and state in ('pending','active') and kind='company')
 or not exists(select 1 from nucleo.organization_memberships where organization_id=inv.organization_id and user_id=inv.invited_by and role_key='owner' and state='active')
 then raise exception 'invitation unavailable' using errcode='42501';end if;
 if exists(select 1 from nucleo.organization_memberships where organization_id=inv.organization_id and user_id=subject) then raise exception 'membership already exists' using errcode='42501';end if;
 insert into nucleo.organization_memberships(organization_id,user_id,role_key,state) values(inv.organization_id,subject,inv.role_key,'active') returning id into member_id;
 update nucleo.team_invitations set state='accepted',accepted_by=subject,accepted_at=now() where id=inv.id;
 insert into nucleo.permission_change_events(organization_id,actor_id,operation,target_id,new_value) values(inv.organization_id,subject,'invitation_accepted',member_id,inv.role_key);
 return inv.organization_id;
end $$;
create function public.nucleo_revoke_invitation(p_org uuid,p_id uuid)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
begin
 if not nucleo.is_org_owner(p_org) then raise exception 'invitation unavailable' using errcode='42501';end if;
 update nucleo.team_invitations set state='revoked' where id=p_id and organization_id=p_org and state='pending';
 if not found then raise exception 'invitation unavailable' using errcode='42501';end if;
 insert into nucleo.permission_change_events(organization_id,actor_id,operation,target_id) values(p_org,auth.uid(),'invitation_revoked',p_id);
end $$;
revoke all on function public.nucleo_invite_member(uuid,text,text),public.nucleo_org_invitations(uuid),public.nucleo_my_invitations(),public.nucleo_accept_invitation(uuid),public.nucleo_revoke_invitation(uuid,uuid) from public,anon,authenticated;
grant execute on function public.nucleo_invite_member(uuid,text,text),public.nucleo_org_invitations(uuid),public.nucleo_my_invitations(),public.nucleo_accept_invitation(uuid),public.nucleo_revoke_invitation(uuid,uuid) to authenticated;
commit;
