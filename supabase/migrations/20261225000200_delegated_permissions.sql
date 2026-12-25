-- Owner-managed action scopes and approval policies, independent per tenant.
-- Listing mutations are not implemented by this migration.
begin;

create table nucleo.permission_definitions (
  action_key text primary key,
  label text not null,
  supports_approval boolean not null default false
);
insert into nucleo.permission_definitions values
 ('listing.create','Cadastrar imóvel',false),
 ('listing.edit_content','Editar descrição e características',false),
 ('listing.edit_price','Alterar valor',true),
 ('listing.edit_terms','Alterar condições comerciais',true),
 ('listing.publish','Publicar anúncio',true),
 ('listing.pause','Despublicar anúncio',true),
 ('listing.mark_sold_rented','Marcar vendido ou alugado',true),
 ('listing.archive','Arquivar anúncio',true),
 ('listing.transfer_assignment','Alterar responsável',true);

create table nucleo.role_template_permissions (
  role_key text not null check (role_key in ('administrator','manager','agent','assistant','finance')),
  action_key text not null references nucleo.permission_definitions(action_key),
  scope text not null check (scope in ('own','assigned','team','organization')),
  primary key(role_key,action_key)
);
insert into nucleo.role_template_permissions values
 ('administrator','listing.create','organization'),
 ('administrator','listing.edit_content','organization'),
 ('manager','listing.create','team'),
 ('manager','listing.edit_content','team'),
 ('agent','listing.create','own'),
 ('agent','listing.edit_content','assigned');

create table nucleo.organization_roles (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references nucleo.organizations(id),
  name text not null check (char_length(btrim(name)) between 2 and 80),
  unique(organization_id,name),
  unique(organization_id,id)
);
alter table nucleo.organization_memberships
  add constraint membership_org_id_unique unique(organization_id,id),
  add column custom_role_id uuid,
  add constraint membership_custom_role_same_org
    foreign key(organization_id,custom_role_id) references nucleo.organization_roles(organization_id,id),
  add constraint owner_cannot_use_custom_role check (role_key <> 'owner' or custom_role_id is null);

create table nucleo.organization_role_permissions (
  organization_id uuid not null,
  role_id uuid not null,
  action_key text not null references nucleo.permission_definitions(action_key),
  scope text not null check (scope in ('none','own','assigned','team','organization')),
  primary key(organization_id,role_id,action_key),
  foreign key(organization_id,role_id) references nucleo.organization_roles(organization_id,id)
);
create table nucleo.membership_permission_overrides (
  organization_id uuid not null,
  membership_id uuid not null,
  action_key text not null references nucleo.permission_definitions(action_key),
  scope text not null check (scope in ('none','own','assigned','team','organization')),
  granted_by uuid not null references auth.users(id),
  granted_at timestamptz not null default now(),
  primary key(organization_id,membership_id,action_key),
  foreign key(organization_id,membership_id) references nucleo.organization_memberships(organization_id,id)
);

create table nucleo.approval_policies (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references nucleo.organizations(id),
  action_key text not null references nucleo.permission_definitions(action_key),
  target_role text check (target_role in ('owner','administrator','manager','agent','assistant','finance')),
  target_member uuid,
  mode text not null check (mode in ('direct','required','denied')),
  changed_by uuid not null references auth.users(id),
  changed_at timestamptz not null default now(),
  check (target_role is null or target_member is null),
  unique nulls not distinct (organization_id,action_key,target_role,target_member),
  foreign key(organization_id,target_member) references nucleo.organization_memberships(organization_id,id)
);

-- All changes to delegation are auditable; this table is write-only to
-- the privileged functions, not to client roles.
create table nucleo.permission_change_events (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references nucleo.organizations(id),
  actor_id uuid not null references auth.users(id),
  operation text not null,
  target_id uuid,
  action_key text,
  previous_value text,
  new_value text,
  occurred_at timestamptz not null default now()
);

create function nucleo.is_org_owner(target_org uuid)
returns boolean language sql stable security definer
set search_path=pg_catalog,nucleo
as $$
 select exists(
   select 1 from nucleo.organization_memberships m
   join nucleo.organizations o on o.id=m.organization_id
   where m.organization_id=target_org and m.user_id=auth.uid()
     and m.state='active' and m.role_key='owner' and o.state in ('pending','active')
 );
$$;

-- Mutations are owner-only for this first implementation. Delegated admin
-- management and invitations are subsequent tasks, not an implicit grant.
create function nucleo.set_member_role(p_org uuid,p_member uuid,p_role text)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare
  old_role text;
begin
  if not nucleo.is_org_owner(p_org) then raise exception 'not authorized' using errcode='42501'; end if;
  if p_role is null or p_role not in ('administrator','manager','agent','assistant','finance') then
    raise exception 'invalid role' using errcode='22023';
  end if;
  select m.role_key into old_role from nucleo.organization_memberships m
    where m.organization_id=p_org and m.id=p_member and m.role_key <> 'owner' and m.state='active' for update;
  if not found then raise exception 'member unavailable' using errcode='42501'; end if;
  update nucleo.organization_memberships set role_key=p_role,custom_role_id=null
    where organization_id=p_org and id=p_member;
  -- Role changes reset individual exceptions, preventing silent retained elevation.
  delete from nucleo.membership_permission_overrides where organization_id=p_org and membership_id=p_member;
  insert into nucleo.permission_change_events(organization_id,actor_id,operation,target_id,previous_value,new_value)
    values(p_org,auth.uid(),'member_role_changed',p_member,old_role,p_role);
end $$;

create function nucleo.create_custom_role(p_org uuid,p_name text)
returns uuid language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare new_id uuid;
begin
  if not nucleo.is_org_owner(p_org) then raise exception 'not authorized' using errcode='42501'; end if;
  if p_name is null or char_length(btrim(p_name)) not between 2 and 80 then raise exception 'invalid name' using errcode='22023'; end if;
  insert into nucleo.organization_roles(organization_id,name) values(p_org,btrim(p_name)) returning id into new_id;
  insert into nucleo.permission_change_events(organization_id,actor_id,operation,target_id,new_value)
    values(p_org,auth.uid(),'custom_role_created',new_id,btrim(p_name));
  return new_id;
end $$;

create function nucleo.set_custom_role_permission(p_org uuid,p_role uuid,p_action text,p_scope text)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare previous_scope text;
begin
  if not nucleo.is_org_owner(p_org) then raise exception 'not authorized' using errcode='42501'; end if;
  if not exists(select 1 from nucleo.organization_roles r where r.organization_id=p_org and r.id=p_role) then raise exception 'role unavailable' using errcode='42501'; end if;
  if p_scope is null or p_scope not in ('none','own','assigned','team','organization')
     or not exists(select 1 from nucleo.permission_definitions d where d.action_key=p_action) then
    raise exception 'invalid permission' using errcode='22023';
  end if;
  select r.scope into previous_scope from nucleo.organization_role_permissions r
    where r.organization_id=p_org and r.role_id=p_role and r.action_key=p_action;
  insert into nucleo.organization_role_permissions(organization_id,role_id,action_key,scope)
    values(p_org,p_role,p_action,p_scope)
    on conflict(organization_id,role_id,action_key) do update set scope=excluded.scope;
  insert into nucleo.permission_change_events(organization_id,actor_id,operation,target_id,action_key,previous_value,new_value)
    values(p_org,auth.uid(),'role_permission_changed',p_role,p_action,previous_scope,p_scope);
end $$;

create function nucleo.assign_custom_role(p_org uuid,p_member uuid,p_role uuid)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare previous_role uuid;
begin
  if not nucleo.is_org_owner(p_org) then raise exception 'not authorized' using errcode='42501'; end if;
  if not exists(select 1 from nucleo.organization_roles r where r.organization_id=p_org and r.id=p_role) then raise exception 'role unavailable' using errcode='42501'; end if;
  select m.custom_role_id into previous_role from nucleo.organization_memberships m
    where m.organization_id=p_org and m.id=p_member and m.role_key<>'owner' and m.state='active' for update;
  if not found then raise exception 'member unavailable' using errcode='42501'; end if;
  -- Base agent prevents inheriting privileged built-in team read through role_key.
  update nucleo.organization_memberships set role_key='agent',custom_role_id=p_role where organization_id=p_org and id=p_member;
  delete from nucleo.membership_permission_overrides where organization_id=p_org and membership_id=p_member;
  insert into nucleo.permission_change_events(organization_id,actor_id,operation,target_id,previous_value,new_value)
    values(p_org,auth.uid(),'custom_role_assigned',p_member,previous_role::text,p_role::text);
end $$;

create function nucleo.set_member_permission(p_org uuid,p_member uuid,p_action text,p_scope text)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare previous_scope text;
begin
  if not nucleo.is_org_owner(p_org) then raise exception 'not authorized' using errcode='42501'; end if;
  if not exists(select 1 from nucleo.organization_memberships m where m.organization_id=p_org and m.id=p_member and m.state='active' and m.role_key<>'owner') then raise exception 'member unavailable' using errcode='42501'; end if;
  if p_scope is null or p_scope not in ('none','own','assigned','team','organization')
     or not exists(select 1 from nucleo.permission_definitions d where d.action_key=p_action) then
    raise exception 'invalid permission' using errcode='22023';
  end if;
  select g.scope into previous_scope from nucleo.membership_permission_overrides g where g.organization_id=p_org and g.membership_id=p_member and g.action_key=p_action;
  insert into nucleo.membership_permission_overrides(organization_id,membership_id,action_key,scope,granted_by)
    values(p_org,p_member,p_action,p_scope,auth.uid())
    on conflict(organization_id,membership_id,action_key) do update
    set scope=excluded.scope,granted_by=excluded.granted_by,granted_at=now();
  insert into nucleo.permission_change_events(organization_id,actor_id,operation,target_id,action_key,previous_value,new_value)
    values(p_org,auth.uid(),'individual_permission_changed',p_member,p_action,previous_scope,p_scope);
end $$;

create function nucleo.set_approval_policy(p_org uuid,p_action text,p_role text,p_member uuid,p_mode text)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare previous_mode text;
begin
  if not nucleo.is_org_owner(p_org) then raise exception 'not authorized' using errcode='42501'; end if;
  if p_mode is null or p_mode not in ('direct','required','denied') or
     (p_role is not null and p_role not in ('owner','administrator','manager','agent','assistant','finance')) or
     (p_role is not null and p_member is not null) or
     not exists(select 1 from nucleo.permission_definitions d where d.action_key=p_action and d.supports_approval) then
    raise exception 'invalid policy' using errcode='22023';
  end if;
  if p_member is not null and not exists(select 1 from nucleo.organization_memberships m where m.organization_id=p_org and m.id=p_member and m.state='active') then raise exception 'member unavailable' using errcode='42501'; end if;
  select p.mode into previous_mode from nucleo.approval_policies p
    where p.organization_id=p_org and p.action_key=p_action and p.target_role is not distinct from p_role and p.target_member is not distinct from p_member;
  insert into nucleo.approval_policies(organization_id,action_key,target_role,target_member,mode,changed_by)
    values(p_org,p_action,p_role,p_member,p_mode,auth.uid())
    on conflict(organization_id,action_key,target_role,target_member)
    do update set mode=excluded.mode,changed_by=excluded.changed_by,changed_at=now();
  insert into nucleo.permission_change_events(organization_id,actor_id,operation,target_id,action_key,previous_value,new_value)
    values(p_org,auth.uid(),'approval_policy_changed',p_member,p_action,previous_mode,concat(coalesce(p_role,'all'),':',p_mode));
end $$;

-- Returns a policy, NOT blanket authorization for a concrete listing.
-- Listing service must enforce object scope, current version, professional
-- verification, platform safety rules and the actual approval workflow.
create function nucleo.get_listing_action_policy(p_org uuid,p_action text)
returns table(effective_scope text,approval_mode text)
language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare
  member_row nucleo.organization_memberships%rowtype;
  resolved_scope text;
  resolved_mode text;
  needs_approval boolean;
begin
  select d.supports_approval into needs_approval from nucleo.permission_definitions d where d.action_key=p_action;
  if not found or not nucleo.is_active_member(p_org) then
    return query select 'none'::text,'denied'::text; return;
  end if;
  select m.* into member_row from nucleo.organization_memberships m where m.organization_id=p_org and m.user_id=auth.uid() and m.state='active';
  if member_row.role_key='owner' then
    resolved_scope:='organization';
  else
    select g.scope into resolved_scope from nucleo.membership_permission_overrides g where g.organization_id=p_org and g.membership_id=member_row.id and g.action_key=p_action;
    if not found then
      if member_row.custom_role_id is not null then
        select r.scope into resolved_scope from nucleo.organization_role_permissions r where r.organization_id=p_org and r.role_id=member_row.custom_role_id and r.action_key=p_action;
      else
        select t.scope into resolved_scope from nucleo.role_template_permissions t where t.role_key=member_row.role_key and t.action_key=p_action;
      end if;
    end if;
  end if;
  if coalesce(resolved_scope,'none')='none' then
    return query select 'none'::text,'denied'::text; return;
  end if;
  if not needs_approval then return query select resolved_scope,'direct'::text; return; end if;
  -- Precedence: member-specific > built-in role > global > safe default.
  select p.mode into resolved_mode from nucleo.approval_policies p where p.organization_id=p_org and p.action_key=p_action and
    (p.target_member=member_row.id or (p.target_member is null and p.target_role=member_row.role_key) or (p.target_member is null and p.target_role is null))
    order by case when p.target_member is not null then 0 when p.target_role is not null then 1 else 2 end limit 1;
  resolved_mode:=coalesce(resolved_mode,case when member_row.role_key='owner' then 'direct' else 'required' end);
  if resolved_mode='denied' then return query select 'none'::text,'denied'::text; return; end if;
  return query select resolved_scope,resolved_mode;
end $$;

-- Sensitive configuration is accessed through reviewed functions, never direct writes.
alter table nucleo.permission_definitions enable row level security;
alter table nucleo.role_template_permissions enable row level security;
alter table nucleo.organization_roles enable row level security;
alter table nucleo.organization_role_permissions enable row level security;
alter table nucleo.membership_permission_overrides enable row level security;
alter table nucleo.approval_policies enable row level security;
alter table nucleo.permission_change_events enable row level security;
revoke all on nucleo.permission_definitions,nucleo.role_template_permissions,nucleo.organization_roles,nucleo.organization_role_permissions,nucleo.membership_permission_overrides,nucleo.approval_policies,nucleo.permission_change_events from public,anon,authenticated;

revoke execute on function nucleo.is_org_owner(uuid),nucleo.set_member_role(uuid,uuid,text),nucleo.create_custom_role(uuid,text),nucleo.set_custom_role_permission(uuid,uuid,text,text),nucleo.assign_custom_role(uuid,uuid,uuid),nucleo.set_member_permission(uuid,uuid,text,text),nucleo.set_approval_policy(uuid,text,text,uuid,text),nucleo.get_listing_action_policy(uuid,text) from public,anon;
grant execute on function nucleo.set_member_role(uuid,uuid,text),nucleo.create_custom_role(uuid,text),nucleo.set_custom_role_permission(uuid,uuid,text,text),nucleo.assign_custom_role(uuid,uuid,uuid),nucleo.set_member_permission(uuid,uuid,text,text),nucleo.set_approval_policy(uuid,text,text,uuid,text),nucleo.get_listing_action_policy(uuid,text) to authenticated;
commit;
