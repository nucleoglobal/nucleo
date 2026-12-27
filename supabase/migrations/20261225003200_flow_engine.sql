begin;
-- Platform-funded pilot. These are operational credits, never invoices.
create table nucleo.flow_engine_policy(
 singleton boolean primary key default true check(singleton),
 enabled boolean not null default false,
 monthly_included integer not null default 100 check(monthly_included between 0 and 1000000),
 monthly_attempt_limit integer not null default 1000 check(monthly_attempt_limit between 0 and 1000000),
 revision bigint not null default 1
);
insert into nucleo.flow_engine_policy default values;
create table nucleo.flow_engine_grants(
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references nucleo.organizations(id),
 period date not null, credits integer not null check(credits between 1 and 1000000),
 reason text not null check(char_length(reason) between 3 and 250),
 actor_id uuid not null references auth.users(id), created_at timestamptz not null default clock_timestamp()
);
create table nucleo.flow_engine_requests(
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references nucleo.organizations(id),
 actor_id uuid not null references auth.users(id), team_id uuid, feature text not null check(feature in ('distribution','sites')),
 period date not null, provider text not null, model text not null,
 status text not null default 'reserved' check(status in ('reserved','completed','failed','unknown')),
 started_at timestamptz not null default clock_timestamp(), finished_at timestamptz,
 input_tokens integer check(input_tokens>=0), output_tokens integer check(output_tokens>=0),
 estimated_cost_microusd bigint check(estimated_cost_microusd>=0)
);
create index flow_engine_requests_period_org on nucleo.flow_engine_requests(period,organization_id);
create index flow_engine_requests_started on nucleo.flow_engine_requests(organization_id,started_at desc);
create index flow_engine_grants_period_org on nucleo.flow_engine_grants(period,organization_id);
create table nucleo.flow_engine_policy_events(
 id uuid primary key default gen_random_uuid(),actor_id uuid not null references auth.users(id),
 enabled boolean not null,monthly_included integer not null,monthly_attempt_limit integer not null,
 revision bigint not null,created_at timestamptz not null default clock_timestamp()
);
alter table nucleo.flow_engine_policy enable row level security;
alter table nucleo.flow_engine_requests enable row level security;
alter table nucleo.flow_engine_grants enable row level security;
alter table nucleo.flow_engine_policy_events enable row level security;
revoke all on nucleo.flow_engine_policy,nucleo.flow_engine_requests,nucleo.flow_engine_grants,nucleo.flow_engine_policy_events from public,anon,authenticated,service_role;

create function nucleo.flow_engine_period()
returns date language sql stable set search_path=pg_catalog
as $$ select date_trunc('month',timezone('UTC',now()))::date; $$;
-- Explicit actor scope: service credential does not bypass organization authorization.
create function nucleo.flow_engine_actor_allowed(p_org uuid,p_actor uuid,p_team uuid,p_feature text)
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select exists(select 1 from nucleo.organizations o join nucleo.organization_memberships m on m.organization_id=o.id
 join auth.users u on u.id=m.user_id
 where o.id=p_org and o.state in ('pending','active') and m.user_id=p_actor and m.state='active' and u.email_confirmed_at is not null
 and ((p_feature='sites' and p_team is null and (m.role_key='owner' or (m.role_key='administrator' and exists(select 1 from nucleo.integration_access a where a.organization_id=p_org and a.member_id=m.id))))
 or (p_feature='distribution' and ((p_team is null and m.role_key in ('owner','administrator'))
 or (p_team is not null and exists(select 1 from nucleo.organization_teams t where t.organization_id=p_org and t.id=p_team and (m.role_key in ('owner','administrator') or (m.role_key='manager' and t.manager_member_id=m.id)))))))); $$;
create function public.nucleo_flow_engine_reserve(p_org uuid,p_actor uuid,p_team uuid,p_feature text,p_provider text,p_model text)
returns uuid language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare v_policy nucleo.flow_engine_policy%rowtype; month_start date:=nucleo.flow_engine_period(); rid uuid; available bigint;
begin
 if not nucleo.flow_engine_actor_allowed(p_org,p_actor,p_team,p_feature) then raise exception 'scope denied' using errcode='42501';end if;
 if p_provider is null or char_length(p_provider) not between 1 and 40 or p_model is null or char_length(p_model) not between 1 and 120 then raise exception 'invalid route' using errcode='22023';end if;
 select * into v_policy from nucleo.flow_engine_policy where singleton for update;
 if not nucleo.flow_engine_actor_allowed(p_org,p_actor,p_team,p_feature) then raise exception 'scope denied' using errcode='42501';end if;
 if not v_policy.enabled then return null;end if;
 -- A crashed worker never receives credits or retries automatically; attempts still count toward the global cap.
 update nucleo.flow_engine_requests set status='unknown',finished_at=clock_timestamp() where organization_id=p_org and status='reserved' and started_at<clock_timestamp()-interval '2 minutes';
 if exists(select 1 from nucleo.flow_engine_requests r where r.organization_id=p_org and (r.status='reserved' or r.started_at>clock_timestamp()-interval '10 seconds')) then return null;end if;
 if (select count(*) from nucleo.flow_engine_requests r where r.period=month_start)>=v_policy.monthly_attempt_limit then return null;end if;
 available:=v_policy.monthly_included+coalesce((select sum(g.credits) from nucleo.flow_engine_grants g where g.organization_id=p_org and g.period=month_start),0);
 if (select count(*) from nucleo.flow_engine_requests r where r.organization_id=p_org and r.period=month_start and r.status in ('completed','reserved'))>=available then return null;end if;
 insert into nucleo.flow_engine_requests(organization_id,actor_id,team_id,feature,period,provider,model) values(p_org,p_actor,p_team,p_feature,month_start,p_provider,p_model) returning id into rid;
 return rid;
end $$;
create function public.nucleo_flow_engine_settle(p_request uuid,p_status text,p_input integer,p_output integer,p_cost bigint)
returns boolean language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin
 if p_status is null or p_status not in ('completed','failed','unknown') or p_input<0 or p_output<0 or p_cost<0 then raise exception 'invalid settlement' using errcode='22023';end if;
 update nucleo.flow_engine_requests set status=p_status,input_tokens=p_input,output_tokens=p_output,estimated_cost_microusd=p_cost,finished_at=clock_timestamp()
 where id=p_request and status='reserved';
 return found;
end $$;
create function public.nucleo_control_flow_policy(p_revision bigint,p_enabled boolean,p_included integer,p_attempts integer)
returns bigint language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ declare new_revision bigint;begin
 if not nucleo.is_control_founder() then raise exception 'founder required' using errcode='42501';end if;
 if p_enabled is null or p_included is null or p_attempts is null or p_included not between 0 and 1000000 or p_attempts not between 0 and 1000000 then raise exception 'invalid policy' using errcode='22023';end if;
 update nucleo.flow_engine_policy set enabled=p_enabled,monthly_included=p_included,monthly_attempt_limit=p_attempts,revision=revision+1 where singleton and revision=p_revision returning revision into new_revision;
 if not found then raise exception 'stale policy' using errcode='40001';end if;
 insert into nucleo.flow_engine_policy_events(actor_id,enabled,monthly_included,monthly_attempt_limit,revision) values(auth.uid(),p_enabled,p_included,p_attempts,new_revision);
 return new_revision;
end $$;
create function public.nucleo_control_flow_grant(p_org uuid,p_credits integer,p_reason text)
returns uuid language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ declare gid uuid;begin
 if not nucleo.is_control_founder() then raise exception 'founder required' using errcode='42501';end if;
 perform 1 from nucleo.flow_engine_policy where singleton for update;
 insert into nucleo.flow_engine_grants(organization_id,period,credits,reason,actor_id) values(p_org,nucleo.flow_engine_period(),p_credits,btrim(p_reason),auth.uid()) returning id into gid;
 return gid;
end $$;
create function public.nucleo_control_flow_usage()
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$ declare month_start date:=nucleo.flow_engine_period();begin
 if not nucleo.is_control_founder() then raise exception 'founder required' using errcode='42501';end if;
 return jsonb_build_object('period',month_start,'policy',(select to_jsonb(p)-'singleton' from nucleo.flow_engine_policy p where singleton),
 'attempts',(select count(*) from nucleo.flow_engine_requests r where r.period=month_start),
 'completed',(select count(*) from nucleo.flow_engine_requests r where r.period=month_start and r.status='completed'),
 'unknown',(select count(*) from nucleo.flow_engine_requests r where r.period=month_start and (r.status='unknown' or (r.status='reserved' and r.started_at<now()-interval '2 minutes'))),
 'tokens',(select coalesce(sum(coalesce(r.input_tokens,0)::bigint+coalesce(r.output_tokens,0)),0) from nucleo.flow_engine_requests r where r.period=month_start),
 'estimated_cost_microusd',(select sum(r.estimated_cost_microusd) from nucleo.flow_engine_requests r where r.period=month_start),
 'unpriced',(select count(*) from nucleo.flow_engine_requests r where r.period=month_start and r.estimated_cost_microusd is null),
 'organizations',(select coalesce(jsonb_agg(to_jsonb(x) order by x.attempts desc,x.name),'[]'::jsonb) from (
 select o.id,o.public_name as name,count(r.id) as attempts,count(r.id) filter(where r.status='completed') as completed,
 (select coalesce(sum(g.credits),0) from nucleo.flow_engine_grants g where g.organization_id=o.id and g.period=month_start) as bonus,
 sum(r.estimated_cost_microusd) as estimated_cost_microusd from nucleo.organizations o left join nucleo.flow_engine_requests r on r.organization_id=o.id and r.period=month_start group by o.id,o.public_name order by count(r.id) desc,o.public_name limit 100
 ) x));
end $$;
revoke all on function nucleo.flow_engine_period(),nucleo.flow_engine_actor_allowed(uuid,uuid,uuid,text),public.nucleo_flow_engine_reserve(uuid,uuid,uuid,text,text,text),public.nucleo_flow_engine_settle(uuid,text,integer,integer,bigint),public.nucleo_control_flow_policy(bigint,boolean,integer,integer),public.nucleo_control_flow_grant(uuid,integer,text),public.nucleo_control_flow_usage() from public,anon,authenticated,service_role;
grant execute on function public.nucleo_flow_engine_reserve(uuid,uuid,uuid,text,text,text),public.nucleo_flow_engine_settle(uuid,text,integer,integer,bigint) to service_role;
grant execute on function public.nucleo_control_flow_policy(bigint,boolean,integer,integer),public.nucleo_control_flow_grant(uuid,integer,text),public.nucleo_control_flow_usage() to authenticated;
commit;
