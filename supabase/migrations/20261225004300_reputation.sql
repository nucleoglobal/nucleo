begin;
-- Reputation belongs to an authenticated portal interaction. CRM-created leads cannot qualify.
create table nucleo.reputation_reviews (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references nucleo.organizations(id),
 member_id uuid,
 author_id uuid not null references auth.users(id),
 lead_id uuid not null references nucleo.flow_leads(id),
 rating smallint not null check(rating between 1 and 5),
 comment text not null default '' check(char_length(comment)<=1500),
 state text not null default 'pending' check(state in ('pending','published','hidden','withdrawn')),
 response text check(char_length(response) between 3 and 1000),
 response_state text check(response_state in ('pending','published','hidden')),
 response_by uuid references auth.users(id),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 foreign key(organization_id,member_id) references nucleo.organization_memberships(organization_id,id),
 unique nulls not distinct(author_id,organization_id,member_id),
 check((response is null)=(response_state is null) and (response is null)=(response_by is null))
);
create index reputation_public_target on nucleo.reputation_reviews(organization_id,member_id,created_at desc,id) where state='published';
create index reputation_queue on nucleo.reputation_reviews(state,updated_at desc,id);
create table nucleo.reputation_reports (
 review_id uuid not null references nucleo.reputation_reviews(id),
 reporter_id uuid not null references auth.users(id),
 reason text not null check(reason in ('privacy','abuse','fraud','irrelevant','other')),
 created_at timestamptz not null default now(),
 resolved_at timestamptz,
 primary key(review_id,reporter_id)
);
create index reputation_open_reports on nucleo.reputation_reports(review_id) where resolved_at is null;
create table nucleo.reputation_audit (
 id bigint generated always as identity primary key,
 review_id uuid not null references nucleo.reputation_reviews(id),
 actor_id uuid not null references auth.users(id),
 operation text not null,
 reason text,
 occurred_at timestamptz not null default now()
);
alter table nucleo.reputation_reviews enable row level security;
alter table nucleo.reputation_reports enable row level security;
alter table nucleo.reputation_audit enable row level security;
revoke all on nucleo.reputation_reviews,nucleo.reputation_reports,nucleo.reputation_audit from public,anon,authenticated;

create function nucleo.reputation_registered() returns boolean
language sql stable security definer set search_path=pg_catalog,nucleo as $$
 select exists(select 1 from auth.users u join nucleo.account_registrations a on a.user_id=u.id where u.id=auth.uid() and u.email_confirmed_at is not null);
$$;
create function nucleo.reputation_org_public(p_org uuid) returns boolean
language sql stable security definer set search_path=pg_catalog,nucleo as $$
 select exists(select 1 from nucleo.organizations o join nucleo.professional_verifications v on v.organization_id=o.id where o.id=p_org and o.state='active' and v.state='verified');
$$;
-- Author must be the very customer who initiated a portal contact and never a member of the reviewed organization.
-- Agency feedback is eligible after 24h even without an answer so silence cannot suppress criticism.
-- Individual feedback uses the actual first-contact event actor, not the currently assigned agent.
create function nucleo.reputation_eligible(p_lead uuid,p_member uuid) returns boolean
language sql stable security definer set search_path=pg_catalog,nucleo as $$
 select nucleo.reputation_registered() and exists(
 select 1 from nucleo.flow_leads l
 where l.id=p_lead and l.customer_user_id=auth.uid() and l.source='Portal' and l.listing_id is not null
 and nucleo.reputation_org_public(l.organization_id)
 and not exists(select 1 from nucleo.organization_memberships m where m.organization_id=l.organization_id and m.user_id=auth.uid())
 and ((p_member is null and (l.first_contact_at is not null or l.created_at<=now()-interval '24 hours'))
 or (p_member is not null and l.first_contact_at is not null and exists(
 select 1 from nucleo.crm_events e join nucleo.organization_memberships m on m.user_id=e.actor_id and m.organization_id=l.organization_id
 where e.lead_id=l.id and e.event='first_contact' and m.id=p_member and m.state='active' and m.user_id<>auth.uid()))));
$$;
create function nucleo.reputation_text_safe(p_text text,p_max integer) returns boolean
language sql immutable set search_path=pg_catalog as $$
 select p_text is not null and char_length(p_text)<=p_max and p_text !~* '(https?://|www\.|[[:alnum:]._%+-]+@[[:alnum:].-]+\.[[:alpha:]]{2,}|([0-9][ .()+-]*){8,})';
$$;
create function public.nucleo_reputation_submit(p_lead uuid,p_member uuid,p_rating integer,p_comment text) returns uuid
language plpgsql security definer set search_path=pg_catalog,nucleo as $$
declare org uuid; rid uuid;
begin
 if not nucleo.reputation_eligible(p_lead,p_member) then raise exception 'review unavailable' using errcode='42501';end if;
 if p_rating is null or p_rating not between 1 and 5 or not nucleo.reputation_text_safe(p_comment,1500) then raise exception 'invalid review' using errcode='22023';end if;
 perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text,943));
 select organization_id into org from nucleo.flow_leads where id=p_lead;
 if exists(select 1 from nucleo.reputation_reviews r where r.author_id=auth.uid() and r.organization_id=org and r.member_id is not distinct from p_member) then raise exception 'review already exists' using errcode='23505';end if;
 if (select count(*) from nucleo.reputation_reviews r where r.author_id=auth.uid() and r.created_at>now()-interval '24 hours')>=10 then raise exception 'review quota' using errcode='54000';end if;
 insert into nucleo.reputation_reviews(organization_id,member_id,author_id,lead_id,rating,comment) values(org,p_member,auth.uid(),p_lead,p_rating,btrim(p_comment)) returning id into rid;
 insert into nucleo.reputation_audit(review_id,actor_id,operation) values(rid,auth.uid(),'submitted');
 return rid;
end $$;
create function public.nucleo_reputation_mine(p_page integer) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog,nucleo as $$
begin
 if not nucleo.reputation_registered() then raise exception 'account required' using errcode='42501';end if;
 if p_page is null or p_page not between 1 and 100000 then raise exception 'invalid page' using errcode='22023';end if;
 return (with candidates as (
 select l.id as lead_id,l.organization_id as org_id,o.public_name as org_name,l.created_at,null::uuid as member_id,null::text as member_name
 from nucleo.flow_leads l join nucleo.organizations o on o.id=l.organization_id
 where l.customer_user_id=auth.uid() and nucleo.reputation_eligible(l.id,null)
 union all
 select l.id,l.organization_id,o.public_name,l.created_at,m.id,p.display_name
 from nucleo.flow_leads l join nucleo.organizations o on o.id=l.organization_id join nucleo.crm_events e on e.lead_id=l.id and e.event='first_contact'
 join nucleo.organization_memberships m on m.organization_id=l.organization_id and m.user_id=e.actor_id join nucleo.profiles p on p.user_id=m.user_id
 where l.customer_user_id=auth.uid() and nucleo.reputation_eligible(l.id,m.id)
 ), targets as (
 select distinct on(c.org_id,c.member_id) c.* from candidates c
 where not exists(select 1 from nucleo.reputation_reviews r where r.author_id=auth.uid() and r.organization_id=c.org_id and r.member_id is not distinct from c.member_id)
 order by c.org_id,c.member_id,c.created_at desc,c.lead_id
 ), available as (select * from targets order by created_at desc,lead_id,member_id limit 20 offset (p_page-1)*20),
 owned as (
 select r.id,r.organization_id as org_id,o.public_name as org_name,r.member_id,p.display_name as member_name,r.rating,r.comment,r.state,r.created_at,
 case when r.state='published' and r.response_state='published' then r.response end as response
 from nucleo.reputation_reviews r join nucleo.organizations o on o.id=r.organization_id left join nucleo.organization_memberships m on m.id=r.member_id left join nucleo.profiles p on p.user_id=m.user_id
 where r.author_id=auth.uid()
 ), recent as (select * from owned order by created_at desc,id limit 20 offset (p_page-1)*20)
 select jsonb_build_object('available_total',(select count(*) from targets),'review_total',(select count(*) from owned),
 'available',(select coalesce(jsonb_agg(to_jsonb(a) order by a.created_at desc,a.lead_id,a.member_id),'[]') from available a),
 'reviews',(select coalesce(jsonb_agg(to_jsonb(r) order by r.created_at desc,r.id),'[]') from recent r)));
end $$;
create function public.nucleo_reputation_withdraw(p_id uuid) returns void
language plpgsql security definer set search_path=pg_catalog,nucleo as $$
begin
 if not nucleo.reputation_registered() then raise exception 'account required' using errcode='42501';end if;
 update nucleo.reputation_reviews set state='withdrawn',updated_at=now() where id=p_id and author_id=auth.uid() and state<>'withdrawn';
 if not found then raise exception 'review unavailable' using errcode='42501';end if;
 update nucleo.reputation_reports set resolved_at=now() where review_id=p_id and resolved_at is null;
 insert into nucleo.reputation_audit(review_id,actor_id,operation) values(p_id,auth.uid(),'withdrawn');
end $$;
create function nucleo.reputation_public_target(p_org uuid,p_member uuid) returns boolean
language sql stable security definer set search_path=pg_catalog,nucleo as $$
 select nucleo.reputation_org_public(p_org) and (p_member is null or exists(
 select 1 from nucleo.organization_memberships m where m.id=p_member and m.organization_id=p_org and m.state='active'
 and exists(select 1 from nucleo.reputation_reviews r where r.member_id=m.id and r.state='published')));
$$;
-- Raw average is visible; ranking uses a fixed five-review prior of 3.5, never paid placement.
create function public.nucleo_reputation_summary(p_orgs uuid[]) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog,nucleo as $$
begin
 if p_orgs is null or cardinality(p_orgs)>100 then raise exception 'invalid targets' using errcode='22023';end if;
 return (select coalesce(jsonb_agg(jsonb_build_object('org_id',s.org_id,'count',s.n,'average',s.avg,'rank',s.rank)),'[]')
 from (select o.id as org_id,count(r.id) as n,round(avg(r.rating),1) as avg,
 case when count(r.id)>0 then round((coalesce(sum(r.rating),0)+17.5)/(count(r.id)+5),6) end as rank
 from nucleo.organizations o left join nucleo.reputation_reviews r on r.organization_id=o.id and r.member_id is null and r.state='published'
 where o.id=any(p_orgs) and nucleo.reputation_org_public(o.id) group by o.id) s);
end $$;
create function public.nucleo_reputation_public(p_org uuid,p_member uuid,p_page integer) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog,nucleo as $$
begin
 if not nucleo.reputation_public_target(p_org,p_member) then return null;end if;
 if p_page is null or p_page not between 1 and 100000 then raise exception 'invalid page' using errcode='22023';end if;
 return (with reviews as (
 select r.id,r.rating,r.comment,r.created_at,case when r.response_state='published' then r.response end as response
 from nucleo.reputation_reviews r where r.organization_id=p_org and r.member_id is not distinct from p_member and r.state='published'
 ), paged as (select * from reviews order by created_at desc,id limit 20 offset (p_page-1)*20),
 pros as (select m.id,p.display_name as name,count(r.id) as count,round(avg(r.rating),1) as average
 from nucleo.organization_memberships m join nucleo.profiles p on p.user_id=m.user_id join nucleo.reputation_reviews r on r.member_id=m.id and r.state='published'
 where m.organization_id=p_org and m.state='active' group by m.id,p.display_name order by count(r.id) desc,m.id limit 30)
 select jsonb_build_object('org_id',p_org,'name',o.public_name,'kind',o.kind,'member_id',p_member,
 'member_name',(select p.display_name from nucleo.organization_memberships m join nucleo.profiles p on p.user_id=m.user_id where m.id=p_member),
 'average',(select round(avg(rating),1) from reviews),'count',(select count(*) from reviews),
 'distribution',(select jsonb_object_agg(n,(select count(*) from reviews r where r.rating=n)) from generate_series(1,5) n),
 'reviews',(select coalesce(jsonb_agg(to_jsonb(p) order by p.created_at desc,p.id),'[]') from paged p),
 'professionals',case when p_member is null then (select coalesce(jsonb_agg(to_jsonb(p) order by p.count desc,p.id),'[]') from pros p) else '[]'::jsonb end)
 from nucleo.organizations o where o.id=p_org);
end $$;
create function public.nucleo_reputation_report(p_id uuid,p_reason text) returns void
language plpgsql security definer set search_path=pg_catalog,nucleo as $$
begin
 if not nucleo.reputation_registered() then raise exception 'account required' using errcode='42501';end if;
 if p_reason is null or p_reason not in ('privacy','abuse','fraud','irrelevant','other') then raise exception 'invalid reason' using errcode='22023';end if;
 perform 1 from nucleo.reputation_reviews r where r.id=p_id and r.state='published' and nucleo.reputation_public_target(r.organization_id,r.member_id) for share;
 if not found then raise exception 'review unavailable' using errcode='42501';end if;
 perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text,944));
 if (select count(*) from nucleo.reputation_reports where reporter_id=auth.uid() and created_at>now()-interval '24 hours')>=20 then raise exception 'report quota' using errcode='54000';end if;
 insert into nucleo.reputation_reports(review_id,reporter_id,reason) values(p_id,auth.uid(),p_reason) on conflict do nothing;
end $$;
create function nucleo.reputation_can_reply(p_org uuid,p_member uuid) returns boolean
language sql stable security definer set search_path=pg_catalog,nucleo as $$
 select nucleo.reputation_registered() and nucleo.is_active_member(p_org) and exists(
 select 1 from nucleo.organization_memberships m where m.organization_id=p_org and m.user_id=auth.uid() and m.state='active'
 and ((p_member is null and m.role_key in ('owner','administrator')) or (p_member is not null and m.id=p_member))
 );
$$;
create function public.nucleo_reputation_professional(p_org uuid,p_page integer) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog,nucleo as $$
begin
 if not nucleo.reputation_registered() or not nucleo.is_active_member(p_org) or not exists(select 1 from nucleo.organization_memberships m where m.organization_id=p_org and m.user_id=auth.uid() and m.state='active' and m.role_key in ('owner','administrator','manager','agent')) then raise exception 'professional unavailable' using errcode='42501';end if;
 if p_page is null or p_page not between 1 and 100000 then raise exception 'invalid page' using errcode='22023';end if;
 return (with visible as (
 select r.id,r.member_id,p.display_name as member_name,r.rating,r.comment,r.created_at,case when r.response_state='published' or nucleo.reputation_can_reply(r.organization_id,r.member_id) then r.response end as response,case when r.response_state='published' or nucleo.reputation_can_reply(r.organization_id,r.member_id) then r.response_state end as response_state,
 nucleo.reputation_can_reply(r.organization_id,r.member_id) and r.response is null as can_reply
 from nucleo.reputation_reviews r left join nucleo.organization_memberships m on m.id=r.member_id left join nucleo.profiles p on p.user_id=m.user_id
 where r.organization_id=p_org and r.state='published'
 and (r.member_id is null or m.user_id=auth.uid() or exists(select 1 from nucleo.organization_memberships a where a.organization_id=p_org and a.user_id=auth.uid() and a.state='active' and a.role_key in ('owner','administrator')))
 ), paged as (select * from visible order by created_at desc,id limit 20 offset (p_page-1)*20)
 select jsonb_build_object('total',(select count(*) from visible),'items',(select coalesce(jsonb_agg(to_jsonb(p) order by p.created_at desc,p.id),'[]') from paged p)));
end $$;
create function public.nucleo_reputation_reply(p_id uuid,p_response text) returns void
language plpgsql security definer set search_path=pg_catalog,nucleo as $$
declare r nucleo.reputation_reviews;
begin
 if not nucleo.reputation_text_safe(p_response,1000) or char_length(btrim(p_response))<3 then raise exception 'invalid response' using errcode='22023';end if;
 select * into r from nucleo.reputation_reviews where id=p_id for update;
 if r.id is null or r.state<>'published' or not nucleo.reputation_can_reply(r.organization_id,r.member_id) or r.response is not null then raise exception 'reply unavailable' using errcode='42501';end if;
 update nucleo.reputation_reviews set response=btrim(p_response),response_state='pending',response_by=auth.uid(),updated_at=now() where id=p_id;
 insert into nucleo.reputation_audit(review_id,actor_id,operation) values(p_id,auth.uid(),'response_submitted');
end $$;
create function public.nucleo_control_reputation(p_filter text,p_q text,p_page integer) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog,nucleo as $$
begin
 if not nucleo.is_control_founder() then raise exception 'control unavailable' using errcode='42501';end if;
 if p_filter is null or p_filter not in ('pending','reported','published','hidden','all') or p_q is null or char_length(p_q)>160 or p_page is null or p_page not between 1 and 100000 then raise exception 'invalid filters' using errcode='22023';end if;
 return (with base as (
 select r.id,o.public_name as org_name,r.organization_id as org_id,p.display_name as member_name,r.rating,r.comment,r.state,r.response,r.response_state,r.created_at,r.updated_at,
 reviewer.display_name as author_name,l.created_at as inquiry_at,l.first_contact_at,
 (select count(*) from nucleo.reputation_reviews history where history.author_id=r.author_id) as author_reviews,
 (select count(*) from nucleo.reputation_reports d where d.review_id=r.id and d.resolved_at is null) as reports,
 (select coalesce(jsonb_agg(distinct d.reason),'[]') from nucleo.reputation_reports d where d.review_id=r.id and d.resolved_at is null) as report_reasons,
 (select jsonb_build_object('operation',a.operation,'reason',a.reason,'date',a.occurred_at) from nucleo.reputation_audit a where a.review_id=r.id and a.reason is not null order by a.id desc limit 1) as last_decision
 from nucleo.reputation_reviews r join nucleo.organizations o on o.id=r.organization_id join nucleo.flow_leads l on l.id=r.lead_id left join nucleo.profiles reviewer on reviewer.user_id=r.author_id left join nucleo.organization_memberships m on m.id=r.member_id left join nucleo.profiles p on p.user_id=m.user_id
 ), matched as (select * from base b where (p_filter='all' or (p_filter='pending' and (b.state='pending' or (b.state='published' and b.response_state='pending'))) or (p_filter='reported' and b.reports>0) or (p_filter='published' and b.state='published') or (p_filter='hidden' and b.state in ('hidden','withdrawn')))
 and (p_q='' or position(nucleo.public_fold(btrim(p_q)) in nucleo.public_fold(b.org_name||' '||coalesce(b.member_name,'')||' '||b.comment))>0)),
 paged as (select * from matched order by updated_at desc,id limit 25 offset (p_page-1)*25)
 select jsonb_build_object('pending',(select count(*) from base where state='pending' or (state='published' and response_state='pending')),
 'reported',(select count(*) from base where reports>0),'published',(select count(*) from base where state='published'),
 'total',(select count(*) from matched),'items',(select coalesce(jsonb_agg(to_jsonb(p) order by p.updated_at desc,p.id),'[]') from paged p)));
end $$;
create function public.nucleo_control_reputation_moderate(p_id uuid,p_action text,p_reason text) returns void
language plpgsql security definer set search_path=pg_catalog,nucleo as $$
declare r nucleo.reputation_reviews;
begin
 if not nucleo.is_control_founder() then raise exception 'control unavailable' using errcode='42501';end if;
 if p_action is null or p_action not in ('publish','hide','publish_response','hide_response','resolve_reports') or p_reason is null or char_length(btrim(p_reason)) not between 3 and 500 then raise exception 'invalid decision' using errcode='22023';end if;
 select * into r from nucleo.reputation_reviews where id=p_id for update;
 if r.id is null or r.state='withdrawn' then raise exception 'review unavailable' using errcode='42501';end if;
 if p_action='publish' and r.state in ('pending','hidden') then update nucleo.reputation_reviews set state='published',updated_at=now() where id=p_id;
 elsif p_action='hide' and r.state in ('pending','published') then update nucleo.reputation_reviews set state='hidden',updated_at=now() where id=p_id;
 elsif p_action='publish_response' and r.state='published' and r.response_state in ('pending','hidden') then update nucleo.reputation_reviews set response_state='published',updated_at=now() where id=p_id;
 elsif p_action='hide_response' and r.state='published' and r.response_state in ('pending','published') then update nucleo.reputation_reviews set response_state='hidden',updated_at=now() where id=p_id;
 elsif p_action='resolve_reports' and exists(select 1 from nucleo.reputation_reports where review_id=p_id and resolved_at is null) then null;
 else raise exception 'decision unavailable' using errcode='22023';end if;
 if p_action in ('publish','hide','resolve_reports') then update nucleo.reputation_reports set resolved_at=now() where review_id=p_id and resolved_at is null;end if;
 insert into nucleo.reputation_audit(review_id,actor_id,operation,reason) values(p_id,auth.uid(),p_action,btrim(p_reason));
end $$;
revoke all on function nucleo.reputation_registered(),nucleo.reputation_org_public(uuid),nucleo.reputation_eligible(uuid,uuid),nucleo.reputation_text_safe(text,integer),nucleo.reputation_public_target(uuid,uuid),nucleo.reputation_can_reply(uuid,uuid) from public,anon,authenticated;
revoke all on function public.nucleo_reputation_submit(uuid,uuid,integer,text),public.nucleo_reputation_mine(integer),public.nucleo_reputation_withdraw(uuid),public.nucleo_reputation_summary(uuid[]),public.nucleo_reputation_public(uuid,uuid,integer),public.nucleo_reputation_report(uuid,text),public.nucleo_reputation_professional(uuid,integer),public.nucleo_reputation_reply(uuid,text),public.nucleo_control_reputation(text,text,integer),public.nucleo_control_reputation_moderate(uuid,text,text) from public,anon,authenticated;
grant execute on function public.nucleo_reputation_summary(uuid[]),public.nucleo_reputation_public(uuid,uuid,integer) to anon,authenticated;
grant execute on function public.nucleo_reputation_submit(uuid,uuid,integer,text),public.nucleo_reputation_mine(integer),public.nucleo_reputation_withdraw(uuid),public.nucleo_reputation_report(uuid,text),public.nucleo_reputation_professional(uuid,integer),public.nucleo_reputation_reply(uuid,text),public.nucleo_control_reputation(text,text,integer),public.nucleo_control_reputation_moderate(uuid,text,text) to authenticated;
commit;
