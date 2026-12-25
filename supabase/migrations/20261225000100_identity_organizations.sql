-- Nucleo: initial tenant boundary. Intended for a standard Supabase database.
-- Data schema is not exposed to the anonymous/public Data API by this migration.
-- All privileged membership changes will use explicit, reviewed server operations.
begin;

create schema if not exists nucleo;
revoke all on schema nucleo from public, anon;
grant usage on schema nucleo to authenticated;

create table nucleo.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null check (char_length(btrim(display_name)) between 2 and 120),
  created_at timestamptz not null default now()
);

create table nucleo.organizations (
  id uuid primary key default gen_random_uuid(),
  public_name text not null check (char_length(btrim(public_name)) between 2 and 160),
  kind text not null check (kind in ('company','independent')),
  state text not null default 'pending' check (state in ('pending','active','suspended','closed')),
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);

create table nucleo.organization_memberships (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references nucleo.organizations(id),
  user_id uuid not null references auth.users(id),
  role_key text not null check (role_key in ('owner','administrator','manager','agent','assistant','finance')),
  state text not null default 'active' check (state in ('invited','active','revoked','suspended')),
  created_at timestamptz not null default now(),
  revoked_at timestamptz,
  unique (organization_id, user_id),
  constraint membership_revocation_consistent check (
    (state = 'revoked' and revoked_at is not null) or
    (state <> 'revoked' and revoked_at is null)
  )
);

create index organization_memberships_user_active_idx
  on nucleo.organization_memberships (user_id, organization_id)
  where state = 'active';

-- Owner-executed helpers avoid self-recursive policies, but only evaluate
-- the authenticated subject and the requested organization's exact scope.
-- No arbitrary user_id parameter and no dynamic SQL.
create function nucleo.is_active_member(target_org uuid)
returns boolean
language sql
stable
security definer
set search_path = pg_catalog, nucleo
as $$
  select exists (
    select 1
    from nucleo.organization_memberships m
    join nucleo.organizations o on o.id = m.organization_id
    where m.organization_id = target_org
      and m.user_id = auth.uid()
      and m.state = 'active'
      and o.state in ('pending','active')
  );
$$;

create function nucleo.can_read_team(target_org uuid)
returns boolean
language sql
stable
security definer
set search_path = pg_catalog, nucleo
as $$
  select exists (
    select 1
    from nucleo.organization_memberships m
    join nucleo.organizations o on o.id = m.organization_id
    where m.organization_id = target_org
      and m.user_id = auth.uid()
      and m.state = 'active'
      and m.role_key in ('owner','administrator')
      and o.state in ('pending','active')
  );
$$;

-- Minimal onboarding. Atomically creates a pending organization and
-- makes the authenticated subject its own initial owner. It does not
-- verify CRECI, enable publication or allow assigning other users.
create function nucleo.create_organization(p_name text, p_kind text)
returns uuid
language plpgsql
security definer
set search_path = pg_catalog, nucleo
as $$
declare
  subject_id uuid := auth.uid();
  new_org uuid;
begin
  if subject_id is null then
    raise exception 'authentication required' using errcode = '28000';
  end if;
  if p_name is null or char_length(btrim(p_name)) not between 2 and 160
     or p_kind is null or p_kind not in ('company','independent') then
    raise exception 'invalid organization input' using errcode = '22023';
  end if;
  insert into nucleo.organizations (public_name,kind,created_by)
  values (btrim(p_name),p_kind,subject_id)
  returning id into new_org;
  insert into nucleo.organization_memberships (organization_id,user_id,role_key,state)
  values (new_org,subject_id,'owner','active');
  return new_org;
end;
$$;

revoke all on all tables in schema nucleo from public, anon, authenticated;
revoke execute on function nucleo.is_active_member(uuid) from public, anon;
revoke execute on function nucleo.can_read_team(uuid) from public, anon;
revoke execute on function nucleo.create_organization(text,text) from public, anon;
grant execute on function nucleo.is_active_member(uuid) to authenticated;
grant execute on function nucleo.can_read_team(uuid) to authenticated;
grant execute on function nucleo.create_organization(text,text) to authenticated;
grant select on nucleo.profiles, nucleo.organizations, nucleo.organization_memberships to authenticated;
grant insert (user_id,display_name), update (display_name) on nucleo.profiles to authenticated;

alter table nucleo.profiles enable row level security;
alter table nucleo.organizations enable row level security;
alter table nucleo.organization_memberships enable row level security;

create policy profiles_select_self on nucleo.profiles
  for select to authenticated using (user_id = (select auth.uid()));
create policy profiles_insert_self on nucleo.profiles
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy profiles_update_self on nucleo.profiles
  for update to authenticated using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

create policy organizations_select_member on nucleo.organizations
  for select to authenticated using (nucleo.is_active_member(id));
create policy memberships_select_scoped on nucleo.organization_memberships
  for select to authenticated using (
    nucleo.is_active_member(organization_id)
    and (user_id = (select auth.uid()) or nucleo.can_read_team(organization_id))
  );

-- Deliberately no direct client write grants or policies on organization and membership.
commit;
