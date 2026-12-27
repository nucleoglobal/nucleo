-- Organizational hierarchy. Existing global Flow versions and lead assignments are preserved.
begin;
create table nucleo.organization_teams(
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references nucleo.organizations(id),
 name text not null check(char_length(btrim(name)) between 2 and 100),
 manager_member_id uuid,
 is_primary boolean not null default false,
 revision bigint not null default 0 check(revision>=0),
 created_at timestamptz not null default now(),
 unique(organization_id,id),
 foreign key(organization_id,manager_member_id) references nucleo.organization_memberships(organization_id,id)
);
create unique index organization_teams_name_idx on nucleo.organization_teams(organization_id,lower(btrim(name)));
create unique index organization_teams_primary_idx on nucleo.organization_teams(organization_id) where is_primary;
create index organization_teams_manager_idx on nucleo.organization_teams(organization_id,manager_member_id);
create table nucleo.organization_team_members(
 organization_id uuid not null,
 member_id uuid not null,
 team_id uuid not null,
 primary key(organization_id,member_id),
 foreign key(organization_id,team_id) references nucleo.organization_teams(organization_id,id),
 foreign key(organization_id,member_id) references nucleo.organization_memberships(organization_id,id)
);
create index organization_team_members_team on nucleo.organization_team_members(organization_id,team_id);
create table nucleo.organization_team_events(
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references nucleo.organizations(id),
 actor_id uuid references auth.users(id),
 operation text not null,
 target_id uuid not null,
 old_value jsonb,
 new_value jsonb,
 occurred_at timestamptz not null default now()
);
create index organization_team_events_recent on nucleo.organization_team_events(organization_id,occurred_at desc);
create table nucleo.team_flow_versions(
 organization_id uuid not null,
 team_id uuid not null,
 revision bigint not null check(revision>0),
 rules jsonb not null check(jsonb_typeof(rules)='array'),
 activated_by uuid not null references auth.users(id),
 activated_at timestamptz not null default now(),
 primary key(organization_id,team_id,revision),
 foreign key(organization_id,team_id) references nucleo.organization_teams(organization_id,id)
);
alter table nucleo.organization_teams enable row level security;
alter table nucleo.organization_team_members enable row level security;
alter table nucleo.organization_team_events enable row level security;
alter table nucleo.team_flow_versions enable row level security;
revoke all on nucleo.organization_teams,nucleo.organization_team_members,nucleo.organization_team_events,nucleo.team_flow_versions from public,anon,authenticated;

insert into nucleo.organization_teams(organization_id,name,is_primary) select id,'Equipe principal',true from nucleo.organizations;
-- Existing agents are not silently assigned to a manager. Place them in the primary team.
insert into nucleo.organization_team_members(organization_id,member_id,team_id)
 select m.organization_id,m.id,t.id from nucleo.organization_memberships m join nucleo.organization_teams t on t.organization_id=m.organization_id and t.is_primary
 where m.role_key='agent' and m.state='active';
create function nucleo.create_primary_team()
returns trigger language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin insert into nucleo.organization_teams(organization_id,name,is_primary) values(new.id,'Equipe principal',true);return new;end $$;
create trigger organization_primary_team after insert on nucleo.organizations for each row execute function nucleo.create_primary_team();

-- All routing and team transfer operations serialize with the existing global workspace row.
create function nucleo.lock_flow_org(p_org uuid)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin
 insert into nucleo.flow_workspaces(organization_id) values(p_org) on conflict do nothing;
 perform 1 from nucleo.flow_workspaces where organization_id=p_org for update;
end $$;
create or replace function nucleo.flow_manager(p_org uuid)
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select nucleo.is_active_member(p_org) and exists(select 1 from nucleo.organization_memberships where organization_id=p_org and user_id=auth.uid() and state='active' and role_key in ('owner','administrator')); $$;
create function nucleo.flow_scope_allowed(p_org uuid,p_team uuid)
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select nucleo.is_active_member(p_org) and
 case when p_team is null then nucleo.flow_manager(p_org)
 else exists(select 1 from nucleo.organization_teams t where t.organization_id=p_org and t.id=p_team and (
 nucleo.flow_manager(p_org) or exists(select 1 from nucleo.organization_memberships m where m.organization_id=p_org and m.id=t.manager_member_id and m.user_id=auth.uid() and m.state='active' and m.role_key='manager'))) end; $$;
create function nucleo.flow_team_participant(p_org uuid,p_team uuid,p_member uuid)
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select exists(select 1 from nucleo.organization_memberships m where m.organization_id=p_org and m.id=p_member and m.state='active' and (
 (m.role_key='agent' and exists(select 1 from nucleo.organization_team_members x where x.organization_id=p_org and x.member_id=m.id and x.team_id=p_team))
 or (m.role_key='manager' and exists(select 1 from nucleo.organization_teams t where t.organization_id=p_org and t.id=p_team and t.manager_member_id=m.id)))); $$;

create function public.nucleo_structure_snapshot(p_org uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare global_access boolean; actor uuid;
begin
 if not nucleo.is_active_member(p_org) then raise exception 'workspace unavailable' using errcode='42501';end if;
 global_access:=nucleo.flow_manager(p_org);
 select id into actor from nucleo.organization_memberships where organization_id=p_org and user_id=auth.uid() and state='active';
 if not global_access and not exists(select 1 from nucleo.organization_teams t join nucleo.organization_memberships m on m.id=t.manager_member_id where t.organization_id=p_org and t.manager_member_id=actor and m.role_key='manager' and m.state='active') then raise exception 'workspace unavailable' using errcode='42501';end if;
 return jsonb_build_object('canManage',global_access,'canSetRoles',nucleo.is_org_owner(p_org),
 'teams',(select coalesce(jsonb_agg(jsonb_build_object('id',t.id,'name',t.name,'manager_id',case when m.state='active' and m.role_key='manager' then t.manager_member_id end,'primary',t.is_primary) order by t.is_primary desc,t.name,t.id),'[]'::jsonb) from nucleo.organization_teams t left join nucleo.organization_memberships m on m.id=t.manager_member_id where t.organization_id=p_org and nucleo.flow_scope_allowed(p_org,t.id)),
 'members',(select coalesce(jsonb_agg(jsonb_build_object('id',m.id,'name',coalesce(p.display_name,'Membro sem perfil'),'role',m.role_key,'team_id',x.team_id) order by p.display_name,m.id),'[]'::jsonb)
 from nucleo.organization_memberships m left join nucleo.profiles p on p.user_id=m.user_id left join nucleo.organization_team_members x on x.organization_id=p_org and x.member_id=m.id
 where m.organization_id=p_org and m.state='active' and (global_access or m.id=actor or (m.role_key='agent' and x.team_id is not null and nucleo.flow_scope_allowed(p_org,x.team_id)))),
 'events',case when global_access then (select coalesce(jsonb_agg(to_jsonb(e) order by e.occurred_at desc,e.id),'[]'::jsonb) from (select e.id,e.operation,e.target_id,e.old_value,e.new_value,e.occurred_at,coalesce(p.display_name,'Sistema') as actor from nucleo.organization_team_events e left join nucleo.profiles p on p.user_id=e.actor_id where e.organization_id=p_org order by e.occurred_at desc,e.id limit 30) e) else '[]'::jsonb end);
end $$;
create function public.nucleo_structure_team(p_org uuid,p_team uuid,p_name text,p_manager uuid)
returns uuid language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare t nucleo.organization_teams%rowtype; result_id uuid;
begin
 if not nucleo.flow_manager(p_org) then raise exception 'workspace unavailable' using errcode='42501';end if;
 perform nucleo.lock_flow_org(p_org);
 if not nucleo.flow_manager(p_org) then raise exception 'workspace unavailable' using errcode='42501';end if;
 if p_name is null or char_length(btrim(p_name)) not between 2 and 100 or (p_manager is not null and not exists(select 1 from nucleo.organization_memberships where organization_id=p_org and id=p_manager and role_key='manager' and state='active')) then raise exception 'invalid team or manager' using errcode='22023';end if;
 if p_team is null then
  insert into nucleo.organization_teams(organization_id,name,manager_member_id) values(p_org,btrim(p_name),p_manager) returning id into result_id;
 else
  select * into t from nucleo.organization_teams where organization_id=p_org and id=p_team for update;
  if not found then raise exception 'team unavailable' using errcode='42501';end if;
  update nucleo.organization_teams set name=btrim(p_name),manager_member_id=p_manager where organization_id=p_org and id=p_team;
  result_id:=p_team;
 end if;
 insert into nucleo.organization_team_events(organization_id,actor_id,operation,target_id,old_value,new_value) values(p_org,auth.uid(),case when p_team is null then 'team_created' else 'team_updated' end,result_id,case when p_team is not null then jsonb_build_object('name',t.name,'manager_id',t.manager_member_id) end,jsonb_build_object('name',btrim(p_name),'manager_id',p_manager));
 return result_id;
end $$;
create function public.nucleo_structure_move(p_org uuid,p_member uuid,p_team uuid,p_expected uuid)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare previous uuid;
begin
 if not nucleo.flow_manager(p_org) then raise exception 'workspace unavailable' using errcode='42501';end if;
 perform nucleo.lock_flow_org(p_org);
 if not nucleo.flow_manager(p_org) then raise exception 'workspace unavailable' using errcode='42501';end if;
 if not exists(select 1 from nucleo.organization_memberships where organization_id=p_org and id=p_member and state='active' and role_key='agent') or (p_team is not null and not exists(select 1 from nucleo.organization_teams where organization_id=p_org and id=p_team)) then raise exception 'member or team unavailable' using errcode='42501';end if;
 select team_id into previous from nucleo.organization_team_members where organization_id=p_org and member_id=p_member;
 if previous is distinct from p_expected then raise exception 'stale team assignment' using errcode='22023';end if;
 if previous is not distinct from p_team then return;end if;
 if p_team is null then delete from nucleo.organization_team_members where organization_id=p_org and member_id=p_member;
 else insert into nucleo.organization_team_members(organization_id,member_id,team_id) values(p_org,p_member,p_team) on conflict(organization_id,member_id) do update set team_id=excluded.team_id;end if;
 insert into nucleo.organization_team_events(organization_id,actor_id,operation,target_id,old_value,new_value) values(p_org,auth.uid(),'agent_moved',p_member,jsonb_build_object('team_id',previous),jsonb_build_object('team_id',p_team));
end $$;
-- Revocation / role changes cannot leave a latent grant that springs back on reactivation.
create function nucleo.cleanup_team_role()
returns trigger language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
begin
 if new.state<>'active' or new.role_key<>'agent' then
  insert into nucleo.organization_team_events(organization_id,actor_id,operation,target_id,old_value,new_value)
  select x.organization_id,auth.uid(),'agent_removed',x.member_id,jsonb_build_object('team_id',x.team_id),jsonb_build_object('team_id',null) from nucleo.organization_team_members x where x.organization_id=new.organization_id and x.member_id=new.id;
  delete from nucleo.organization_team_members where organization_id=new.organization_id and member_id=new.id;
 end if;
 if new.state<>'active' or new.role_key<>'manager' then
  insert into nucleo.organization_team_events(organization_id,actor_id,operation,target_id,old_value,new_value)
  select t.organization_id,auth.uid(),'manager_removed',t.id,jsonb_build_object('manager_id',new.id),jsonb_build_object('manager_id',null) from nucleo.organization_teams t where t.organization_id=new.organization_id and t.manager_member_id=new.id;
  update nucleo.organization_teams set manager_member_id=null where organization_id=new.organization_id and manager_member_id=new.id;
 end if;
 return new;
end $$;
create function nucleo.serialize_team_role_change()
returns trigger language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin perform nucleo.lock_flow_org(new.organization_id);return new;end $$;
create trigger serialize_team_role_change_before_update before update of role_key,state on nucleo.organization_memberships for each row when(old.role_key is distinct from new.role_key or old.state is distinct from new.state) execute function nucleo.serialize_team_role_change();
create trigger cleanup_team_role_after_update after update of role_key,state on nucleo.organization_memberships for each row when(old.role_key is distinct from new.role_key or old.state is distinct from new.state) execute function nucleo.cleanup_team_role();

alter table nucleo.flow_leads add column team_id uuid,add column team_revision bigint,add column team_rule_index integer,add column global_team_target uuid;
alter table nucleo.flow_leads add foreign key(organization_id,team_id) references nucleo.organization_teams(organization_id,id);
alter table nucleo.flow_leads add foreign key(organization_id,global_team_target) references nucleo.organization_teams(organization_id,id);
create index flow_leads_team_recent on nucleo.flow_leads(organization_id,team_id,created_at desc);
create index flow_leads_team_rotation on nucleo.flow_leads(organization_id,team_id,team_revision,team_rule_index) where assigned_member is not null;
-- Backfill team of previously assigned agents, without changing the assigned member or global rotation.
update nucleo.flow_leads l set team_id=x.team_id from nucleo.organization_team_members x where l.organization_id=x.organization_id and l.assigned_member=x.member_id;

create function nucleo.flow_validate_scoped(p_org uuid,p_team uuid,p_rules jsonb)
returns void language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare r jsonb; t jsonb; seen uuid[]; mid uuid; w int;
begin
 if p_rules is null or jsonb_typeof(p_rules)<>'array' or octet_length(p_rules::text)>100000 then raise exception 'invalid rules' using errcode='22023';end if;
 for r in select value from jsonb_array_elements(p_rules) loop
  if r->>'mode'='team' then
   if p_team is not null or jsonb_typeof(r->'targets') is distinct from 'array' or jsonb_array_length(r->'targets')=0 then raise exception 'invalid team rule' using errcode='22023';end if;
   perform nucleo.flow_validate(p_org,jsonb_build_array(r||'{"mode":"queue","targets":[]}'::jsonb));
   seen:='{}'::uuid[];
   for t in select value from jsonb_array_elements(r->'targets') loop
    if jsonb_typeof(t)<>'object' or not(t ?& array['id','weight']) or (t-array['id','weight'])<>'{}'::jsonb or coalesce(t->>'id','') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' or jsonb_typeof(t->'weight') is distinct from 'number' or coalesce(t->>'weight','') !~ '^[0-9]{1,3}$' then raise exception 'invalid team target' using errcode='22023';end if;
    mid:=(t->>'id')::uuid;w:=(t->>'weight')::int;
    if mid=any(seen) or w not between 1 and 100 or not exists(select 1 from nucleo.organization_teams where organization_id=p_org and id=mid) then raise exception 'team unavailable' using errcode='22023';end if;
    seen:=array_append(seen,mid);
   end loop;
  else
   perform nucleo.flow_validate(p_org,jsonb_build_array(r));
   if p_team is not null and exists(select 1 from jsonb_array_elements(r->'targets') t where not nucleo.flow_team_participant(p_org,p_team,(t->>'id')::uuid)) then raise exception 'participant outside team' using errcode='22023';end if;
  end if;
 end loop;
end $$;

create function public.nucleo_flow_scope_snapshot(p_org uuid,p_team uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare rev bigint; rr jsonb; scope_name text; versions jsonb;
begin
 if not nucleo.flow_scope_allowed(p_org,p_team) then raise exception 'workspace unavailable' using errcode='42501';end if;
 if p_team is null then
  scope_name:='Flow Global';select revision into rev from nucleo.flow_workspaces where organization_id=p_org;
  select rules into rr from nucleo.flow_versions where organization_id=p_org and revision=rev;
  select coalesce(jsonb_agg(to_jsonb(v) order by v.revision desc),'[]'::jsonb) into versions from (select revision,activated_at from nucleo.flow_versions where organization_id=p_org order by revision desc limit 20) v;
 else
  select revision,name into rev,scope_name from nucleo.organization_teams where organization_id=p_org and id=p_team;
  select rules into rr from nucleo.team_flow_versions where organization_id=p_org and team_id=p_team and revision=rev;
  select coalesce(jsonb_agg(to_jsonb(v) order by v.revision desc),'[]'::jsonb) into versions from (select revision,activated_at from nucleo.team_flow_versions where organization_id=p_org and team_id=p_team order by revision desc limit 20) v;
 end if;
 return jsonb_build_object('revision',coalesce(rev,0),'rules',coalesce(rr,'[]'::jsonb),'scope_name',scope_name,'team_id',p_team,
 'teams',case when p_team is null then (select coalesce(jsonb_agg(jsonb_build_object('id',t.id,'name',t.name) order by t.name,t.id),'[]'::jsonb) from nucleo.organization_teams t where t.organization_id=p_org) else '[]'::jsonb end,
 'members',(select coalesce(jsonb_agg(jsonb_build_object('id',m.id,'name',coalesce(p.display_name,'Membro sem perfil'),'role',m.role_key) order by p.display_name,m.id),'[]'::jsonb) from nucleo.organization_memberships m left join nucleo.profiles p on p.user_id=m.user_id where m.organization_id=p_org and m.state='active' and m.role_key in ('owner','administrator','manager','agent') and (p_team is null or nucleo.flow_team_participant(p_org,p_team,m.id))),
 'history',versions,
 'leads',(select coalesce(jsonb_agg(to_jsonb(l) order by created_at desc,id),'[]'::jsonb) from (select l.id,l.name,l.purpose,l.source,l.region,l.assigned_member,case when p_team is null then l.revision else coalesce(l.team_revision,0) end as revision,case when p_team is null then l.rule_index else l.team_rule_index end as rule_index,l.created_at,l.team_id,t.name as team_name from nucleo.flow_leads l left join nucleo.organization_teams t on t.organization_id=p_org and t.id=l.team_id where l.organization_id=p_org and (p_team is null or l.team_id=p_team) order by l.created_at desc,l.id limit 30) l),
 'total',(select count(*) from nucleo.flow_leads where organization_id=p_org and (p_team is null or team_id=p_team)),
 'queued',(select count(*) from nucleo.flow_leads where organization_id=p_org and (p_team is null or team_id=p_team) and assigned_member is null));
end $$;
create or replace function public.nucleo_flow_snapshot(p_org uuid)
returns jsonb language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select public.nucleo_flow_scope_snapshot(p_org,null); $$;
create function public.nucleo_flow_scope_activate(p_org uuid,p_team uuid,p_expected bigint,p_rules jsonb)
returns bigint language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare rev bigint;
begin
 if not nucleo.flow_scope_allowed(p_org,p_team) then raise exception 'workspace unavailable' using errcode='42501';end if;
 perform nucleo.lock_flow_org(p_org);
 if not nucleo.flow_scope_allowed(p_org,p_team) then raise exception 'workspace unavailable' using errcode='42501';end if;
 if p_team is null then select revision into rev from nucleo.flow_workspaces where organization_id=p_org;
 else select revision into rev from nucleo.organization_teams where organization_id=p_org and id=p_team;end if;
 if rev is distinct from p_expected then raise exception 'stale revision' using errcode='22023';end if;
 perform nucleo.flow_validate_scoped(p_org,p_team,p_rules);
 if p_team is null then
 insert into nucleo.flow_versions(organization_id,revision,rules,activated_by) values(p_org,rev+1,p_rules,auth.uid());
 update nucleo.flow_workspaces set revision=rev+1 where organization_id=p_org;
 else
 insert into nucleo.team_flow_versions(organization_id,team_id,revision,rules,activated_by) values(p_org,p_team,rev+1,p_rules,auth.uid());
 update nucleo.organization_teams set revision=rev+1 where organization_id=p_org and id=p_team;
 end if;
 return rev+1;
end $$;
create or replace function public.nucleo_flow_activate(p_org uuid,p_expected bigint,p_rules jsonb)
returns bigint language sql security definer set search_path=pg_catalog,nucleo
as $$ select public.nucleo_flow_scope_activate(p_org,null,p_expected,p_rules); $$;

-- Weighted selection uses existing lead history, not an AI invocation.
create function nucleo.flow_choose_target(p_org uuid,p_team uuid,p_rule jsonb,p_count bigint)
returns uuid language sql stable security definer set search_path=pg_catalog,nucleo
as $$
 with eligible as (
 select (x.value->>'id')::uuid as id,x.ordinality,(x.value->>'weight')::int as weight from jsonb_array_elements(p_rule->'targets') with ordinality x
 where case when p_rule->>'mode'='team' then p_team is null and exists(select 1 from nucleo.organization_teams t where t.organization_id=p_org and t.id=(x.value->>'id')::uuid)
 when p_team is not null then nucleo.flow_team_participant(p_org,p_team,(x.value->>'id')::uuid)
 else exists(select 1 from nucleo.organization_memberships m where m.organization_id=p_org and m.id=(x.value->>'id')::uuid and m.state='active' and m.role_key in ('owner','administrator','manager','agent')) end
 ), ranked as(select id,ordinality,sum(weight) over(order by ordinality) cumulative,sum(weight) over() total from eligible)
 select id from ranked where cumulative>p_count%total order by ordinality limit 1;
$$;
create function nucleo.flow_member_team(p_org uuid,p_member uuid)
returns uuid language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select x.team_id from nucleo.organization_team_members x where x.organization_id=p_org and x.member_id=p_member and nucleo.flow_team_participant(p_org,x.team_id,p_member); $$;
create function nucleo.flow_ingress_allowed(p_org uuid,p_team uuid,p_creator uuid)
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select nucleo.is_active_member(p_org) and exists(select 1 from nucleo.organization_memberships m where m.organization_id=p_org and m.id=p_creator and m.user_id=auth.uid() and m.state='active' and (
 (m.role_key in ('owner','administrator') and (p_team is null or exists(select 1 from nucleo.organization_teams where organization_id=p_org and id=p_team)))
 or (m.role_key='manager' and p_team is not null and nucleo.flow_scope_allowed(p_org,p_team))
 or (m.role_key='agent' and (case when p_team is null then nucleo.flow_member_team(p_org,m.id) is null else nucleo.flow_team_participant(p_org,p_team,m.id) end)))); $$;
create function public.nucleo_flow_scope_register(p_org uuid,p_team uuid,p_id uuid,p_name text,p_contact text,p_purpose text,p_source text,p_region text,p_category text)
returns jsonb language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare creator uuid; assigned uuid; dest_team uuid:=p_team; global_target uuid; rev bigint:=0; team_rev bigint; rr jsonb; idx integer; team_idx integer; selected_rule jsonb; n bigint; minute_of_day integer; existing nucleo.flow_leads%rowtype;
begin
 select id into creator from nucleo.organization_memberships where organization_id=p_org and user_id=auth.uid() and state='active';
 if not nucleo.flow_ingress_allowed(p_org,p_team,creator) then raise exception 'workspace unavailable' using errcode='42501';end if;
 if p_id is null or p_name is null or p_contact is null or p_purpose is null or p_source is null or p_region is null or p_category is null then raise exception 'invalid lead' using errcode='22023';end if;
 perform nucleo.lock_flow_org(p_org);
 if not nucleo.flow_ingress_allowed(p_org,p_team,creator) then raise exception 'workspace unavailable' using errcode='42501';end if;
 select * into existing from nucleo.flow_leads where id=p_id and organization_id=p_org and created_by_member=creator;
 if found then
 if p_team is not null and existing.team_id is distinct from p_team then raise exception 'lead unavailable' using errcode='42501';end if;
 return jsonb_build_object('id',existing.id,'assigned_member',existing.assigned_member,'team_id',existing.team_id);end if;
 minute_of_day:=extract(hour from timezone('America/Sao_Paulo',now()))::int*60+extract(minute from timezone('America/Sao_Paulo',now()))::int;
 if p_team is null then
  select revision into rev from nucleo.flow_workspaces where organization_id=p_org;
  select rules into rr from nucleo.flow_versions where organization_id=p_org and revision=rev;
  select value,ordinality::int into selected_rule,idx from jsonb_array_elements(coalesce(rr,'[]'::jsonb)) with ordinality where nucleo.flow_match(value,p_purpose,p_source,p_region,p_category,minute_of_day) order by ordinality limit 1;
  if selected_rule->>'mode'='own' then assigned:=creator;
  elsif selected_rule->>'mode'='round_robin' then
   select count(*) into n from nucleo.flow_leads where organization_id=p_org and revision=rev and rule_index=idx and assigned_member is not null and global_team_target is null;
   assigned:=nucleo.flow_choose_target(p_org,null,selected_rule,n);
  elsif selected_rule->>'mode'='team' then
   select count(*) into n from nucleo.flow_leads where organization_id=p_org and revision=rev and rule_index=idx and global_team_target is not null;
   global_target:=nucleo.flow_choose_target(p_org,null,selected_rule,n);dest_team:=global_target;
  end if;
  if assigned is not null then dest_team:=nucleo.flow_member_team(p_org,assigned);end if;
 end if;
 if p_team is not null or global_target is not null then
  select revision into team_rev from nucleo.organization_teams where organization_id=p_org and id=dest_team;
  select rules into rr from nucleo.team_flow_versions where organization_id=p_org and team_id=dest_team and revision=team_rev;
  select value,ordinality::int into selected_rule,team_idx from jsonb_array_elements(coalesce(rr,'[]'::jsonb)) with ordinality where nucleo.flow_match(value,p_purpose,p_source,p_region,p_category,minute_of_day) order by ordinality limit 1;
  if selected_rule->>'mode'='own' and nucleo.flow_team_participant(p_org,dest_team,creator) then assigned:=creator;
  elsif selected_rule->>'mode'='round_robin' then
   select count(*) into n from nucleo.flow_leads where organization_id=p_org and team_id=dest_team and team_revision=team_rev and team_rule_index=team_idx and assigned_member is not null;
   assigned:=nucleo.flow_choose_target(p_org,dest_team,selected_rule,n);
  end if;
 end if;
 insert into nucleo.flow_leads(id,organization_id,name,contact,purpose,source,region,category,created_by_member,assigned_member,revision,rule_index,team_id,team_revision,team_rule_index,global_team_target)
 values(p_id,p_org,btrim(p_name),btrim(p_contact),p_purpose,btrim(p_source),btrim(p_region),p_category,creator,assigned,rev,idx,dest_team,team_rev,team_idx,global_target);
 return jsonb_build_object('id',p_id,'assigned_member',assigned,'team_id',dest_team);
end $$;
-- Legacy global endpoint cannot be used to bypass the team's scope.
create or replace function public.nucleo_flow_register_lead(p_org uuid,p_id uuid,p_name text,p_contact text,p_purpose text,p_source text,p_region text,p_category text)
returns jsonb language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare m nucleo.organization_memberships%rowtype; team uuid;
begin
 select * into m from nucleo.organization_memberships where organization_id=p_org and user_id=auth.uid() and state='active';
 if m.role_key='manager' then raise exception 'select team' using errcode='42501';end if;
 if m.role_key='agent' then team:=nucleo.flow_member_team(p_org,m.id);end if;
 return public.nucleo_flow_scope_register(p_org,team,p_id,p_name,p_contact,p_purpose,p_source,p_region,p_category);
end $$;
create function public.nucleo_flow_scope_claim_ai(p_org uuid,p_team uuid)
returns boolean language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare n integer;
begin
 if not nucleo.flow_scope_allowed(p_org,p_team) then raise exception 'workspace unavailable' using errcode='42501';end if;
 insert into nucleo.flow_ai_throttle as t(organization_id,window_start,requests) values(p_org,clock_timestamp(),1)
 on conflict(organization_id) do update set
 window_start=case when t.window_start<=clock_timestamp()-interval '1 minute' then clock_timestamp() else t.window_start end,
 requests=case when t.window_start<=clock_timestamp()-interval '1 minute' then 1 else t.requests+1 end
 where t.window_start<=clock_timestamp()-interval '1 minute' or t.requests<6
 returning requests into n;
 return n is not null;
end $$;
create or replace function public.nucleo_flow_claim_ai(p_org uuid)
returns boolean language sql security definer set search_path=pg_catalog,nucleo
as $$ select public.nucleo_flow_scope_claim_ai(p_org,null); $$;
revoke all on function nucleo.create_primary_team(),nucleo.lock_flow_org(uuid),nucleo.flow_scope_allowed(uuid,uuid),nucleo.flow_team_participant(uuid,uuid,uuid),nucleo.cleanup_team_role(),nucleo.serialize_team_role_change(),nucleo.flow_validate_scoped(uuid,uuid,jsonb),nucleo.flow_choose_target(uuid,uuid,jsonb,bigint),nucleo.flow_member_team(uuid,uuid),nucleo.flow_ingress_allowed(uuid,uuid,uuid) from public,anon,authenticated;
revoke all on function public.nucleo_structure_snapshot(uuid),public.nucleo_structure_team(uuid,uuid,text,uuid),public.nucleo_structure_move(uuid,uuid,uuid,uuid),public.nucleo_flow_scope_snapshot(uuid,uuid),public.nucleo_flow_scope_activate(uuid,uuid,bigint,jsonb),public.nucleo_flow_scope_register(uuid,uuid,uuid,text,text,text,text,text,text),public.nucleo_flow_scope_claim_ai(uuid,uuid) from public,anon,authenticated;
grant execute on function public.nucleo_structure_snapshot(uuid),public.nucleo_structure_team(uuid,uuid,text,uuid),public.nucleo_structure_move(uuid,uuid,uuid,uuid),public.nucleo_flow_scope_snapshot(uuid,uuid),public.nucleo_flow_scope_activate(uuid,uuid,bigint,jsonb),public.nucleo_flow_scope_register(uuid,uuid,uuid,text,text,text,text,text,text),public.nucleo_flow_scope_claim_ai(uuid,uuid) to authenticated;
commit;
