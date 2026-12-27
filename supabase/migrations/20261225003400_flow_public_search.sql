begin;
-- Public search is funded by the platform, never by an agency's allowance.
alter table nucleo.flow_engine_policy add column public_search_enabled boolean not null default false,
 add column public_search_monthly_limit integer not null default 250 check(public_search_monthly_limit between 0 and 1000000),
 add column public_search_hourly_limit integer not null default 6 check(public_search_hourly_limit between 0 and 1000),
 add column public_search_daily_limit integer not null default 15 check(public_search_daily_limit between 0 and 10000);
alter table nucleo.flow_engine_requests alter column organization_id drop not null,
 alter column actor_id drop not null,
 add column visitor_hash text;
alter table nucleo.flow_engine_requests drop constraint flow_engine_requests_feature_check;
alter table nucleo.flow_engine_requests add constraint flow_engine_requests_feature_check check(feature in ('distribution','sites','search')),
 add constraint flow_engine_requests_scope_check check(
 (feature='search' and organization_id is null and actor_id is null and team_id is null and visitor_hash is not null and visitor_hash ~ '^[a-f0-9]{64}$')
 or (feature in ('distribution','sites') and organization_id is not null and actor_id is not null and visitor_hash is null));
create index flow_engine_requests_public_visitor on nucleo.flow_engine_requests(visitor_hash,started_at desc) where feature='search';
create index flow_engine_requests_public_period on nucleo.flow_engine_requests(period) where feature='search';
create table nucleo.flow_search_policy_events(
 id uuid primary key default gen_random_uuid(),actor_id uuid not null references auth.users(id),
 enabled boolean not null,monthly_limit integer not null,hourly_limit integer not null,daily_limit integer not null,revision bigint not null,
 created_at timestamptz not null default clock_timestamp()
);
alter table nucleo.flow_search_policy_events enable row level security;
revoke all on nucleo.flow_search_policy_events from public,anon,authenticated,service_role;

-- Same policy row lock as professional Flow. The total monthly limit applies
-- atomically to both public and professional calls, including failed attempts.
create function public.nucleo_flow_search_reserve(p_visitor text,p_provider text,p_model text)
returns uuid language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ declare v_policy nucleo.flow_engine_policy%rowtype; month_start date:=nucleo.flow_engine_period(); rid uuid;
begin
 if p_visitor is null or p_visitor !~ '^[a-f0-9]{64}$' or p_provider is null or char_length(p_provider) not between 1 and 40 or p_model is null or char_length(p_model) not between 1 and 120 then
 raise exception 'invalid search route' using errcode='22023';end if;
 select * into v_policy from nucleo.flow_engine_policy where singleton for update;
 if not v_policy.enabled or not v_policy.public_search_enabled then return null;end if;
 update nucleo.flow_engine_requests set status='unknown',finished_at=clock_timestamp()
 where feature='search' and visitor_hash=p_visitor and status='reserved' and started_at<clock_timestamp()-interval '2 minutes';
 if exists(select 1 from nucleo.flow_engine_requests r where r.feature='search' and r.visitor_hash=p_visitor and r.status='reserved') then return null;end if;
 if (select count(*) from nucleo.flow_engine_requests r where r.period=month_start)>=v_policy.monthly_attempt_limit then return null;end if;
 if (select count(*) from nucleo.flow_engine_requests r where r.feature='search' and r.period=month_start)>=v_policy.public_search_monthly_limit then return null;end if;
 if (select count(*) from nucleo.flow_engine_requests r where r.feature='search' and r.visitor_hash=p_visitor and r.started_at>clock_timestamp()-interval '1 hour')>=v_policy.public_search_hourly_limit then return null;end if;
 if (select count(*) from nucleo.flow_engine_requests r where r.feature='search' and r.visitor_hash=p_visitor and r.started_at>clock_timestamp()-interval '24 hours')>=v_policy.public_search_daily_limit then return null;end if;
 if (select count(*) from nucleo.flow_engine_requests r where r.feature='search' and r.visitor_hash=p_visitor and r.started_at>clock_timestamp()-interval '1 minute')>=2 then return null;end if;
 insert into nucleo.flow_engine_requests(feature,period,provider,model,visitor_hash)
 values('search',month_start,p_provider,p_model,p_visitor) returning id into rid;
 return rid;
end $$;

create function public.nucleo_control_search_policy(p_revision bigint,p_enabled boolean,p_monthly integer,p_hourly integer,p_daily integer)
returns bigint language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ declare new_revision bigint;begin
 if not nucleo.is_control_founder() then raise exception 'founder required' using errcode='42501';end if;
 if p_enabled is null or p_monthly is null or p_hourly is null or p_daily is null or p_daily not between 0 and 10000 or p_monthly not between 0 and 1000000 or p_hourly not between 0 and 1000 then raise exception 'invalid search policy' using errcode='22023';end if;
 update nucleo.flow_engine_policy set public_search_enabled=p_enabled,public_search_monthly_limit=p_monthly,
 public_search_hourly_limit=p_hourly,public_search_daily_limit=p_daily,revision=revision+1 where singleton and revision=p_revision returning revision into new_revision;
 if not found then raise exception 'stale policy' using errcode='40001';end if;
 insert into nucleo.flow_search_policy_events(actor_id,enabled,monthly_limit,hourly_limit,daily_limit,revision)
 values(auth.uid(),p_enabled,p_monthly,p_hourly,p_daily,new_revision);
 return new_revision;
end $$;

create or replace function public.nucleo_control_flow_usage()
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
 'public_search',(select jsonb_build_object('attempts',count(*),'completed',count(*) filter(where r.status='completed'),'estimated_cost_microusd',sum(r.estimated_cost_microusd)) from nucleo.flow_engine_requests r where r.period=month_start and r.feature='search'),
 'organizations',(select coalesce(jsonb_agg(to_jsonb(x) order by x.attempts desc,x.name),'[]'::jsonb) from (
 select o.id,o.public_name as name,count(r.id) as attempts,count(r.id) filter(where r.status='completed') as completed,
 (select coalesce(sum(g.credits),0) from nucleo.flow_engine_grants g where g.organization_id=o.id and g.period=month_start) as bonus,
 sum(r.estimated_cost_microusd) as estimated_cost_microusd from nucleo.organizations o left join nucleo.flow_engine_requests r on r.organization_id=o.id and r.period=month_start group by o.id,o.public_name order by count(r.id) desc,o.public_name limit 100
 ) x));
end $$;
revoke all on function public.nucleo_flow_search_reserve(text,text,text),public.nucleo_control_search_policy(bigint,boolean,integer,integer,integer) from public,anon,authenticated,service_role;
grant execute on function public.nucleo_flow_search_reserve(text,text,text) to service_role;
grant execute on function public.nucleo_control_search_policy(bigint,boolean,integer,integer,integer) to authenticated;
commit;
