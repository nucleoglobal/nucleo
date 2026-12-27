-- Scoped management aggregates. No customer contacts or private property fields.
begin;
alter table nucleo.listings add column performance_team_id uuid,
 add constraint listings_performance_team_fk foreign key(organization_id,performance_team_id) references nucleo.organization_teams(organization_id,id);
-- Historic drafts have no trustworthy creation-team snapshot. Do not guess one.
create function nucleo.capture_listing_performance_team()
returns trigger language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin new.performance_team_id:=nucleo.flow_member_team(new.organization_id,new.created_by_membership_id);return new;end $$;
create trigger listing_performance_team_insert before insert on nucleo.listings for each row execute function nucleo.capture_listing_performance_team();
create function nucleo.protect_listing_performance_team() returns trigger language plpgsql set search_path=pg_catalog
as $$ begin if new.performance_team_id is distinct from old.performance_team_id then raise exception 'creation team immutable' using errcode='22023';end if;return new;end $$;
create trigger listing_performance_team_immutable before update of performance_team_id on nucleo.listings for each row execute function nucleo.protect_listing_performance_team();
create index performance_listing_period on nucleo.listings(organization_id,created_at,performance_team_id);
create index crm_events_performance on nucleo.crm_events(lead_id,occurred_at) where after_stage in ('visit','proposal','won');
create table nucleo.performance_goals(
 organization_id uuid not null references nucleo.organizations(id),
 month date not null check(extract(day from month)=1),
 scope_kind text not null check(scope_kind in ('organization','team','member')),
 scope_id uuid not null,
 metric text not null check(metric in ('leads','contacts','visits','proposals','closed','listings','exclusive')),
 target integer not null check(target between 1 and 1000000),
 updated_by uuid not null references auth.users(id),
 updated_at timestamptz not null default clock_timestamp(),
 primary key(organization_id,month,scope_kind,scope_id,metric)
);
create table nucleo.performance_goal_events(
 id uuid primary key default gen_random_uuid(),organization_id uuid not null references nucleo.organizations(id),
 month date not null,scope_kind text not null,scope_id uuid not null,metric text not null,
 old_target integer,new_target integer,actor_id uuid not null references auth.users(id),occurred_at timestamptz not null default clock_timestamp()
);
alter table nucleo.performance_goals enable row level security;
alter table nucleo.performance_goal_events enable row level security;
revoke all on nucleo.performance_goals,nucleo.performance_goal_events from public,anon,authenticated;

create function nucleo.performance_scope(p_org uuid,p_requested text)
returns text language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare m nucleo.organization_memberships; s text;
begin
 m:=nucleo.crm_member(p_org);
 if m.id is null then raise exception 'performance unavailable' using errcode='42501';end if;
 s:=coalesce(nullif(p_requested,''),case when m.role_key in ('owner','administrator') then 'organization' when m.role_key='manager' then 'managed' else 'mine' end);
 if s='mine' or (s='organization' and m.role_key in ('owner','administrator')) or (s='managed' and m.role_key='manager') then return s;end if;
 if s ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' and m.role_key in ('owner','administrator','manager') then
  if nucleo.flow_scope_allowed(p_org,s::uuid) then return s::uuid::text;end if;
 end if;
 raise exception 'performance scope unavailable' using errcode='42501';
end $$;
-- Managed scope never implies global data, including when a manager has no teams.
create function nucleo.performance_in_scope(p_org uuid,p_scope text,p_actor uuid,p_team uuid,p_member uuid)
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select case when p_scope='organization' then true when p_scope='mine' then p_member=p_actor
 when p_scope='managed' then p_team is not null and nucleo.flow_scope_allowed(p_org,p_team)
 else p_team::text=p_scope end; $$;
create function nucleo.performance_goal_allowed(p_org uuid,p_kind text,p_id uuid)
returns boolean language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare m nucleo.organization_memberships;
begin
 m:=nucleo.crm_member(p_org);
 if m.id is null or m.role_key not in ('owner','administrator','manager') or p_id is null then return false;end if;
 if p_kind='organization' then return p_id=p_org and m.role_key in ('owner','administrator');end if;
 if p_kind='team' then return nucleo.flow_scope_allowed(p_org,p_id);end if;
 if p_kind='member' then
  return exists(select 1 from nucleo.organization_memberships r where r.organization_id=p_org and r.id=p_id and r.state='active' and r.role_key in ('owner','administrator','manager','agent') and
   (m.role_key in ('owner','administrator') or (r.role_key='agent' and exists(select 1 from nucleo.organization_team_members tm where tm.organization_id=p_org and tm.member_id=r.id and nucleo.flow_scope_allowed(p_org,tm.team_id)))));
 end if;
 return false;
end $$;
create function public.nucleo_performance_set_goal(p_org uuid,p_month date,p_kind text,p_id uuid,p_metric text,p_target integer)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare previous int;
begin
 if not nucleo.performance_goal_allowed(p_org,p_kind,p_id) then raise exception 'goal unavailable' using errcode='42501';end if;
 if p_month is null or extract(day from p_month)<>1 or p_month<'2000-01-01'::date or p_month>'2100-12-01'::date or p_metric is null or p_metric not in ('leads','contacts','visits','proposals','closed','listings','exclusive') or (p_target is not null and p_target not between 1 and 1000000) then raise exception 'invalid goal' using errcode='22023';end if;
 perform nucleo.lock_flow_org(p_org);
 if not nucleo.performance_goal_allowed(p_org,p_kind,p_id) then raise exception 'goal unavailable' using errcode='42501';end if;
 select target into previous from nucleo.performance_goals where organization_id=p_org and month=p_month and scope_kind=p_kind and scope_id=p_id and metric=p_metric;
 if previous is not distinct from p_target then return;end if;
 if p_target is null then delete from nucleo.performance_goals where organization_id=p_org and month=p_month and scope_kind=p_kind and scope_id=p_id and metric=p_metric;
 else insert into nucleo.performance_goals(organization_id,month,scope_kind,scope_id,metric,target,updated_by) values(p_org,p_month,p_kind,p_id,p_metric,p_target,auth.uid())
 on conflict(organization_id,month,scope_kind,scope_id,metric) do update set target=excluded.target,updated_by=auth.uid(),updated_at=clock_timestamp();end if;
 insert into nucleo.performance_goal_events(organization_id,month,scope_kind,scope_id,metric,old_target,new_target,actor_id) values(p_org,p_month,p_kind,p_id,p_metric,previous,p_target,auth.uid());
end $$;

create function public.nucleo_performance_snapshot(p_org uuid,p_month date default null,p_scope text default null)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare m nucleo.organization_memberships; s text; mon date; a timestamptz; b timestamptz; goal_kind text; goal_id uuid;
begin
 m:=nucleo.crm_member(p_org);s:=nucleo.performance_scope(p_org,p_scope);
 mon:=coalesce(p_month,date_trunc('month',timezone('America/Sao_Paulo',statement_timestamp()))::date);
 if extract(day from mon)<>1 or mon<'2000-01-01'::date or mon>'2100-12-01'::date then raise exception 'invalid month' using errcode='22023';end if;
 a:=mon::timestamp at time zone 'America/Sao_Paulo'; b:=(mon+interval '1 month') at time zone 'America/Sao_Paulo';
 if s='organization' then goal_kind:='organization';goal_id:=p_org;
 elsif s='mine' then goal_kind:='member';goal_id:=m.id;
 elsif s<>'managed' then goal_kind:='team';goal_id:=s::uuid;end if;
 return (with
 scoped_leads as materialized (
 select l.id,coalesce(l.crm_responsible_member,l.assigned_member) as member_id,l.created_at,l.first_contact_at,l.crm_stage
 from nucleo.flow_leads l where l.organization_id=p_org and nucleo.performance_in_scope(p_org,s,m.id,l.team_id,coalesce(l.crm_responsible_member,l.assigned_member))
 and (l.created_at>=a and l.created_at<b or l.first_contact_at>=a and l.first_contact_at<b or exists(select 1 from nucleo.crm_events e where e.lead_id=l.id and e.occurred_at>=a and e.occurred_at<b and e.after_stage in ('visit','proposal','won') and e.before_stage is distinct from e.after_stage))
 ), stage_events as (
 select e.lead_id,bool_or(e.after_stage='visit') as visit,bool_or(e.after_stage='proposal') as proposal,bool_or(e.after_stage='won') as won
 from nucleo.crm_events e join scoped_leads sl on sl.id=e.lead_id where e.occurred_at>=a and e.occurred_at<b and e.after_stage in ('visit','proposal','won') and e.before_stage is distinct from e.after_stage group by e.lead_id
 ), lead_roll as (
 select grouping(l.member_id)=1 as is_total,l.member_id,
 count(*) filter(where l.created_at>=a and l.created_at<b) as leads,
 count(*) filter(where l.first_contact_at>=a and l.first_contact_at<b) as contacts,
 count(*) filter(where l.created_at>=a and l.created_at<b and l.crm_stage='new' and l.first_contact_at is null and l.created_at<=statement_timestamp()-interval '15 min') as overdue,
 count(*) filter(where l.created_at>=a and l.created_at<b and l.crm_stage='won') as cohort_won,
 count(*) filter(where e.visit) as visits,count(*) filter(where e.proposal) as proposals,count(*) filter(where e.won) as closed,
 round(avg(extract(epoch from l.first_contact_at-l.created_at)/60) filter(where l.first_contact_at>=a and l.first_contact_at<b),1) as avg_minutes,
 count(*) filter(where l.first_contact_at>=a and l.first_contact_at<b and l.first_contact_at-l.created_at<=interval '15 minutes') as on_time
 from scoped_leads l left join stage_events e on e.lead_id=l.id group by grouping sets ((l.member_id),())
 ), listing_roll as (
 select grouping(l.created_by_membership_id)=1 as is_total,l.created_by_membership_id as member_id,count(*) as listings,
 count(*) filter(where pm.exclusive is true and pm."authorization"='written') as exclusive
 from nucleo.listings l left join nucleo.listing_private_management pm on pm.listing_id=l.id
 where l.organization_id=p_org and l.created_at>=a and l.created_at<b and nucleo.performance_in_scope(p_org,s,m.id,l.performance_team_id,l.created_by_membership_id)
 group by grouping sets ((l.created_by_membership_id),())
 ), eligible_people as (
 select r.id from nucleo.organization_memberships r where r.organization_id=p_org and r.state='active' and r.role_key in ('owner','administrator','manager','agent') and (
 s='organization' or (s='mine' and r.id=m.id) or exists(select 1 from nucleo.organization_teams t where t.organization_id=p_org and nucleo.performance_in_scope(p_org,s,m.id,t.id,r.id) and (t.manager_member_id=r.id or exists(select 1 from nucleo.organization_team_members tm where tm.organization_id=p_org and tm.team_id=t.id and tm.member_id=r.id))))
 ), row_keys as (
 select true as is_total,null::uuid as member_id
 union select false,id from eligible_people
 union select false,member_id from lead_roll where not is_total and member_id is not null
 union select false,member_id from listing_roll where not is_total and member_id is not null
 ), metrics as (
 select k.is_total,k.member_id,coalesce(pr.display_name,'Membro sem perfil') as name,coalesce(r.role_key,'') as role,
 jsonb_build_object('leads',coalesce(l.leads,0),'contacts',coalesce(l.contacts,0),'overdue',coalesce(l.overdue,0),'visits',coalesce(l.visits,0),'proposals',coalesce(l.proposals,0),'closed',coalesce(l.closed,0),'listings',coalesce(p.listings,0),'exclusive',coalesce(p.exclusive,0),
 'cohort_won',coalesce(l.cohort_won,0),'avg_minutes',l.avg_minutes,'on_time',coalesce(l.on_time,0)) as stats,
 case when not k.is_total and (k.member_id=m.id or nucleo.performance_goal_allowed(p_org,'member',k.member_id)) then
 (select coalesce(jsonb_object_agg(g.metric,g.target),'{}'::jsonb) from nucleo.performance_goals g where g.organization_id=p_org and g.month=mon and g.scope_kind='member' and g.scope_id=k.member_id) else '{}'::jsonb end as goals,
 not k.is_total and nucleo.performance_goal_allowed(p_org,'member',k.member_id) as can_set
 from row_keys k left join lead_roll l on l.is_total=k.is_total and l.member_id is not distinct from k.member_id left join listing_roll p on p.is_total=k.is_total and p.member_id is not distinct from k.member_id
 left join nucleo.organization_memberships r on r.organization_id=p_org and r.id=k.member_id left join nucleo.profiles pr on pr.user_id=r.user_id
 )
 select jsonb_build_object('month',to_char(mon,'YYYY-MM'),'scope',s,'scope_name',case when s='organization' then 'Toda a imobiliária' when s='mine' then 'Meu desempenho' when s='managed' then 'Minhas equipes' else (select t.name from nucleo.organization_teams t where t.organization_id=p_org and t.id::text=s) end,
 'scopes',(select coalesce(jsonb_agg(jsonb_build_object('id',x.id,'name',x.name) order by x.ord,x.name),'[]'::jsonb) from (
 select 'mine'::text id,'Meu desempenho'::text name,2 ord union all select 'organization','Toda a imobiliária',0 where m.role_key in ('owner','administrator') union all select 'managed','Minhas equipes',0 where m.role_key='manager'
 union all select t.id::text,t.name,1 from nucleo.organization_teams t where t.organization_id=p_org and m.role_key in ('owner','administrator','manager') and nucleo.flow_scope_allowed(p_org,t.id)
 ) x),
 'values',(select stats from metrics where is_total),
 'goal_scope',case when goal_id is not null then jsonb_build_object('kind',goal_kind,'id',goal_id,'can_set',nucleo.performance_goal_allowed(p_org,goal_kind,goal_id),'goals',(select coalesce(jsonb_object_agg(g.metric,g.target),'{}'::jsonb) from nucleo.performance_goals g where g.organization_id=p_org and g.month=mon and g.scope_kind=goal_kind and g.scope_id=goal_id)) end,
 'members',(select coalesce(jsonb_agg(jsonb_build_object('id',member_id,'name',name,'role',role,'values',stats,'goals',goals,'can_set',can_set) order by (stats->>'closed')::bigint desc,(stats->>'leads')::bigint desc,name,member_id),'[]'::jsonb) from metrics where not is_total)));
end $$;
revoke all on function nucleo.capture_listing_performance_team(),nucleo.protect_listing_performance_team(),nucleo.performance_scope(uuid,text),nucleo.performance_in_scope(uuid,text,uuid,uuid,uuid),nucleo.performance_goal_allowed(uuid,text,uuid),public.nucleo_performance_snapshot(uuid,date,text),public.nucleo_performance_set_goal(uuid,date,text,uuid,text,integer) from public,anon,authenticated;
grant execute on function public.nucleo_performance_snapshot(uuid,date,text),public.nucleo_performance_set_goal(uuid,date,text,uuid,text,integer) to authenticated;
commit;
