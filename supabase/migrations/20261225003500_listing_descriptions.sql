begin;
-- One allowance per organization, independent of other Flow features.
alter table nucleo.flow_engine_policy add column description_monthly_included integer not null default 20 check(description_monthly_included between 0 and 1000000);
alter table nucleo.flow_engine_requests add column listing_id uuid references nucleo.listings(id);
alter table nucleo.flow_engine_requests drop constraint flow_engine_requests_feature_check, drop constraint flow_engine_requests_scope_check;
alter table nucleo.flow_engine_requests add constraint flow_engine_requests_feature_check check(feature in ('distribution','sites','search','description')),
 add constraint flow_engine_requests_scope_check check(
 (feature='search' and organization_id is null and actor_id is null and team_id is null and listing_id is null and visitor_hash is not null and visitor_hash ~ '^[a-f0-9]{64}$')
 or (feature in ('distribution','sites') and organization_id is not null and actor_id is not null and visitor_hash is null and listing_id is null)
 or (feature='description' and organization_id is not null and actor_id is not null and visitor_hash is null and team_id is null));
create index flow_description_org_period on nucleo.flow_engine_requests(organization_id,period) where feature='description';

-- Use exactly the existing listing permissions. The explicit actor is verified by the trusted gateway.
create function nucleo.flow_description_allowed(p_org uuid,p_listing uuid)
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select exists(select 1 from nucleo.organization_memberships m join nucleo.organizations o on o.id=m.organization_id join auth.users u on u.id=m.user_id
 where m.organization_id=p_org and m.user_id=auth.uid() and m.state='active' and o.state in ('pending','active') and u.email_confirmed_at is not null)
 and case when p_listing is null then
 exists(select 1 from nucleo.get_listing_action_policy(p_org,'listing.create') p where p.effective_scope in ('own','assigned','organization'))
 and exists(select 1 from nucleo.get_listing_action_policy(p_org,'listing.edit_content') p where p.effective_scope in ('own','assigned','organization'))
 else exists(select 1 from nucleo.listings l where l.id=p_listing and l.organization_id=p_org and nucleo.can_edit_draft_content(l.id)) end; $$;

create function public.nucleo_description_balance(p_org uuid,p_listing uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$ declare included integer; used bigint; begin
 if not nucleo.flow_description_allowed(p_org,p_listing) then raise exception 'scope denied' using errcode='42501'; end if;
 select description_monthly_included into included from nucleo.flow_engine_policy where singleton;
 select count(*) into used from nucleo.flow_engine_requests r where r.organization_id=p_org and r.period=nucleo.flow_engine_period() and r.feature='description' and r.status='completed';
 return jsonb_build_object('total',included,'remaining',greatest(included-used,0));
end $$;

create or replace function public.nucleo_flow_engine_reserve(p_org uuid,p_actor uuid,p_team uuid,p_feature text,p_provider text,p_model text)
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
 if (select count(*) from nucleo.flow_engine_requests r where r.organization_id=p_org and r.period=month_start and r.feature in ('distribution','sites') and r.status in ('completed','reserved'))>=available then return null;end if;
 insert into nucleo.flow_engine_requests(organization_id,actor_id,team_id,feature,period,provider,model) values(p_org,p_actor,p_team,p_feature,month_start,p_provider,p_model) returning id into rid;
 return rid;
end $$;

create function public.nucleo_flow_description_reserve(p_org uuid,p_actor uuid,p_listing uuid,p_provider text,p_model text)
returns uuid language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare v_policy nucleo.flow_engine_policy%rowtype; month_start date:=nucleo.flow_engine_period(); rid uuid;
 previous_sub text:=current_setting('request.jwt.claim.sub',true); previous_claims text:=current_setting('request.jwt.claims',true); allowed boolean;
begin
 if p_actor is null or p_org is null or p_provider is null or char_length(p_provider) not between 1 and 40 or p_model is null or char_length(p_model) not between 1 and 120 then raise exception 'invalid route' using errcode='22023';end if;
 select * into v_policy from nucleo.flow_engine_policy where singleton for update;
 -- Service-only RPC: evaluate the shared authorization helpers with the verified actor,
 -- restore request context before any ledger mutation. No impersonation is exposed to clients.
 perform set_config('request.jwt.claim.sub',p_actor::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',p_actor,'role','authenticated')::text,true);
 allowed:=nucleo.flow_description_allowed(p_org,p_listing);
 perform set_config('request.jwt.claim.sub',coalesce(previous_sub,''),true);
 perform set_config('request.jwt.claims',coalesce(previous_claims,''),true);
 if not allowed then raise exception 'scope denied' using errcode='42501';end if;
 if not v_policy.enabled then return null;end if;
 update nucleo.flow_engine_requests set status='unknown',finished_at=clock_timestamp() where organization_id=p_org and status='reserved' and started_at<clock_timestamp()-interval '2 minutes';
 if exists(select 1 from nucleo.flow_engine_requests r where r.organization_id=p_org and (r.status='reserved' or r.started_at>clock_timestamp()-interval '10 seconds')) then return null;end if;
 if (select count(*) from nucleo.flow_engine_requests r where r.period=month_start)>=v_policy.monthly_attempt_limit then return null;end if;
 if (select count(*) from nucleo.flow_engine_requests r where r.organization_id=p_org and r.period=month_start and r.feature='description' and r.status in ('completed','reserved'))>=v_policy.description_monthly_included then return null;end if;
 insert into nucleo.flow_engine_requests(organization_id,actor_id,listing_id,feature,period,provider,model) values(p_org,p_actor,p_listing,'description',month_start,p_provider,p_model) returning id into rid;
 return rid;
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
 select o.id,o.public_name as name,count(r.id) as attempts,count(r.id) filter(where r.status='completed' and r.feature in ('distribution','sites')) as completed,
 count(r.id) filter(where r.status='completed' and r.feature='description') as description_completed,
 (select coalesce(sum(g.credits),0) from nucleo.flow_engine_grants g where g.organization_id=o.id and g.period=month_start) as bonus,
 sum(r.estimated_cost_microusd) as estimated_cost_microusd from nucleo.organizations o left join nucleo.flow_engine_requests r on r.organization_id=o.id and r.period=month_start group by o.id,o.public_name order by count(r.id) desc,o.public_name limit 100
 ) x));
end $$;

revoke all on function nucleo.flow_description_allowed(uuid,uuid),public.nucleo_description_balance(uuid,uuid),public.nucleo_flow_description_reserve(uuid,uuid,uuid,text,text) from public,anon,authenticated,service_role;
grant execute on function public.nucleo_description_balance(uuid,uuid) to authenticated;
grant execute on function public.nucleo_flow_description_reserve(uuid,uuid,uuid,text,text) to service_role;
commit;
