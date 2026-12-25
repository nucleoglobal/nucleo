-- Professional verification and release eligibility; no public catalog activation here.
begin;
create table nucleo.platform_reviewers (
 user_id uuid primary key references auth.users(id) on delete cascade,
 enabled boolean not null default true,
 created_at timestamptz not null default now()
);
create table nucleo.professional_verifications (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references nucleo.organizations(id),
 submitted_by uuid not null references auth.users(id),
 creci_number text not null check(char_length(creci_number) between 1 and 30),
 uf text not null check(uf in ('AC','AL','AP','AM','BA','CE','DF','ES','GO','MA','MT','MS','MG','PA','PB','PR','PE','PI','RJ','RN','RS','RO','RR','SC','SP','SE','TO')),
 registration_kind text not null check(registration_kind in ('company','independent')),
 cnpj text check(cnpj is null or cnpj ~ '^[A-Z0-9]{12}[0-9]{2}$'),
 state text not null default 'pending' check(state in ('pending','verified','rejected','revoked')),
 created_at timestamptz not null default now(),
 check((registration_kind='company')=(cnpj is not null))
);
create unique index one_open_verification on nucleo.professional_verifications(organization_id) where state in ('pending','verified');
-- Duplicate verified registration identities are not silently activated.
create unique index one_verified_creci on nucleo.professional_verifications(uf,registration_kind,(regexp_replace(upper(creci_number),'[^A-Z0-9]','','g'))) where state='verified';
create unique index one_verified_cnpj on nucleo.professional_verifications(cnpj) where state='verified' and cnpj is not null;
create table nucleo.verification_events (
 id uuid primary key default gen_random_uuid(),
 verification_id uuid not null references nucleo.professional_verifications(id),
 reviewer_id uuid not null references auth.users(id),
 decision text not null check(decision in ('verified','rejected','revoked')),
 source_reference text not null check(char_length(btrim(source_reference)) between 3 and 500),
 review_note text not null check(char_length(btrim(review_note)) between 3 and 1000),
 occurred_at timestamptz not null default now()
);
create table nucleo.release_requests (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references nucleo.organizations(id),
 listing_id uuid not null,
 requester_member_id uuid not null,
 verification_id uuid not null references nucleo.professional_verifications(id),
 listing_version bigint not null,
 intake_revision bigint not null,
 policy_event_count bigint not null,
 state text not null check(state in ('pending_internal','ready','rejected','stale')),
 decided_by uuid references auth.users(id),
 decision_reason text,
 created_at timestamptz not null default now(),
 decided_at timestamptz,
 foreign key(organization_id,listing_id) references nucleo.listings(organization_id,id),
 foreign key(organization_id,requester_member_id) references nucleo.organization_memberships(organization_id,id)
);
create index release_listing_recent on nucleo.release_requests(listing_id,created_at desc);
create unique index release_one_open on nucleo.release_requests(listing_id) where state in ('pending_internal','ready');
create table nucleo.release_duplicate_flags (
 id uuid primary key default gen_random_uuid(),
 request_id uuid not null references nucleo.release_requests(id),
 candidate_request_id uuid not null references nucleo.release_requests(id),
 created_at timestamptz not null default now(),
 unique(request_id,candidate_request_id),
 check(request_id<>candidate_request_id)
);
alter table nucleo.platform_reviewers enable row level security;
alter table nucleo.professional_verifications enable row level security;
alter table nucleo.verification_events enable row level security;
alter table nucleo.release_requests enable row level security;
alter table nucleo.release_duplicate_flags enable row level security;
revoke all on nucleo.platform_reviewers,nucleo.professional_verifications,nucleo.verification_events,nucleo.release_requests,nucleo.release_duplicate_flags from public,anon,authenticated;

create function nucleo.is_platform_reviewer()
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select exists(select 1 from nucleo.platform_reviewers r join auth.users u on u.id=r.user_id where r.user_id=auth.uid() and r.enabled and u.email_confirmed_at is not null); $$;
create function public.nucleo_is_reviewer()
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select nucleo.is_platform_reviewer(); $$;
create function public.nucleo_verification_status(p_org uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare v nucleo.professional_verifications%rowtype; owner_access boolean; kind text;
begin
 if not nucleo.is_active_member(p_org) then raise exception 'organization unavailable' using errcode='42501';end if;
 owner_access:=nucleo.is_org_owner(p_org);
 select o.kind into kind from nucleo.organizations o where o.id=p_org;
 select * into v from nucleo.professional_verifications where organization_id=p_org order by case when state in ('pending','verified') then 0 else 1 end,created_at desc,id desc limit 1;
 return jsonb_build_object('kind',kind,'can_submit',owner_access and coalesce(v.state,'none') not in ('pending','verified'),'state',coalesce(v.state,'none'),
 'creci',case when owner_access then v.creci_number else null end,'uf',case when owner_access then v.uf else null end,'cnpj',case when owner_access then v.cnpj else null end);
end $$;
create function public.nucleo_submit_verification(p_org uuid,p_creci text,p_uf text,p_cnpj text)
returns uuid language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare kind text; verification_id uuid;
begin
 if not nucleo.is_org_owner(p_org) then raise exception 'verification unavailable' using errcode='42501';end if;
 select o.kind into kind from nucleo.organizations o where o.id=p_org;
 if p_creci is null or p_creci !~ '^[0-9A-Za-z ./-]{1,30}$' or p_creci !~ '[0-9]' or p_uf is null
 or (kind='company' and (p_cnpj is null or p_cnpj !~ '^[A-Z0-9]{12}[0-9]{2}$')) or (kind='independent' and p_cnpj is not null)
 then raise exception 'invalid credential format' using errcode='22023';end if;
 insert into nucleo.professional_verifications(organization_id,submitted_by,creci_number,uf,registration_kind,cnpj)
 values(p_org,auth.uid(),upper(btrim(p_creci)),upper(btrim(p_uf)),kind,p_cnpj) returning id into verification_id;
 return verification_id;
end $$;
create function public.nucleo_review_verification(p_id uuid,p_decision text,p_source text,p_note text)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare v nucleo.professional_verifications%rowtype;
begin
 if not nucleo.is_platform_reviewer() then raise exception 'review unavailable' using errcode='42501';end if;
 select * into v from nucleo.professional_verifications where id=p_id for update;
 if not found or exists(select 1 from nucleo.organization_memberships where organization_id=v.organization_id and user_id=auth.uid()) or v.submitted_by=auth.uid()
 then raise exception 'review unavailable' using errcode='42501';end if;
 if p_decision is null or not ((v.state='pending' and p_decision in ('verified','rejected')) or (v.state='verified' and p_decision='revoked'))
 or p_source is null or char_length(btrim(p_source)) not between 3 and 500 or p_note is null or char_length(btrim(p_note)) not between 3 and 1000
 then raise exception 'invalid decision' using errcode='22023';end if;
 update nucleo.professional_verifications set state=p_decision where id=v.id;
 insert into nucleo.verification_events(verification_id,reviewer_id,decision,source_reference,review_note) values(v.id,auth.uid(),p_decision,btrim(p_source),btrim(p_note));
 if p_decision='verified' then update nucleo.organizations set state='active' where id=v.organization_id and state='pending';end if;
 if p_decision='revoked' then update nucleo.organizations set state='pending' where id=v.organization_id and state='active';end if;
end $$;

-- Comparison is a conservative exact normalized address signal, never an AI claim or a merge.
create function nucleo.address_key(d nucleo.listing_details)
returns text language sql immutable set search_path=pg_catalog,nucleo
as $$ select regexp_replace(lower(btrim(d.uf)||'|'||btrim(d.city)||'|'||btrim(d.street)||'|'||btrim(d.street_number)||'|'||btrim(d.complement)),'[[:space:]]+',' ','g'); $$;
create function nucleo.release_is_current(r nucleo.release_requests)
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$
 select exists(select 1 from nucleo.listings l join nucleo.listing_details d on d.listing_id=l.id
 join nucleo.professional_verifications v on v.id=r.verification_id and v.organization_id=l.organization_id
 join nucleo.organizations o on o.id=l.organization_id
 join nucleo.organization_memberships m on m.id=r.requester_member_id and m.organization_id=l.organization_id
 where l.id=r.listing_id and l.organization_id=r.organization_id and l.version=r.listing_version and d.revision=r.intake_revision
 and v.state='verified' and o.state='active' and m.state='active'
 and r.policy_event_count=(select count(*) from nucleo.permission_change_events e where e.organization_id=r.organization_id));
$$;
create function nucleo.flag_address_candidates(p_request uuid)
returns void language sql security definer set search_path=pg_catalog,nucleo
as $$
 insert into nucleo.release_duplicate_flags(request_id,candidate_request_id)
 select r.id,other.id from nucleo.release_requests r
 join nucleo.listing_details d on d.listing_id=r.listing_id
 join nucleo.release_requests other on other.id<>r.id and other.listing_id<>r.listing_id and other.state='ready'
 join nucleo.listing_details od on od.listing_id=other.listing_id
 where r.id=p_request and r.state='ready' and nucleo.release_is_current(other)
 and nucleo.address_key(d)=nucleo.address_key(od)
 on conflict do nothing;
$$;
create function public.nucleo_release_status(p_listing uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare l nucleo.listings%rowtype; m nucleo.organization_memberships%rowtype; r nucleo.release_requests%rowtype; scope_value text; mode_value text; eligible boolean; allowed boolean;
begin
 if not nucleo.can_read_draft(p_listing) then raise exception 'draft unavailable' using errcode='42501';end if;
 select * into l from nucleo.listings where id=p_listing;
 select * into m from nucleo.organization_memberships where organization_id=l.organization_id and user_id=auth.uid() and state='active';
 select effective_scope,approval_mode into scope_value,mode_value from nucleo.get_listing_action_policy(l.organization_id,'listing.publish');
 allowed:=coalesce(mode_value in ('direct','required') and (scope_value='organization' or (scope_value='own' and m.id=l.created_by_membership_id) or (scope_value='assigned' and m.id=l.assigned_membership_id)),false);
 eligible:=exists(select 1 from nucleo.professional_verifications v join nucleo.organizations o on o.id=v.organization_id where v.organization_id=l.organization_id and v.state='verified' and o.state='active');
 select * into r from nucleo.release_requests where listing_id=p_listing order by case when state in ('pending_internal','ready') then 0 else 1 end,created_at desc,id desc limit 1;
 return jsonb_build_object('verified',eligible,'complete',exists(select 1 from nucleo.listing_details where listing_id=p_listing),
 'allowed',allowed,'mode',mode_value,'state',case when r.state in ('pending_internal','ready') and not nucleo.release_is_current(r) then 'stale' else coalesce(r.state,'none') end,
 'request_id',r.id,'can_decide',coalesce(r.state='pending_internal' and nucleo.release_is_current(r) and m.role_key='owner' and r.requester_member_id<>m.id,false));
end $$;
create function public.nucleo_request_release(p_listing uuid)
returns text language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare l nucleo.listings%rowtype; d nucleo.listing_details%rowtype; m nucleo.organization_memberships%rowtype; status_data jsonb; v uuid; request_id uuid; mode_value text;
begin
 if not nucleo.can_read_draft(p_listing) then raise exception 'draft unavailable' using errcode='42501';end if;
 select * into l from nucleo.listings where id=p_listing for update;
 status_data:=public.nucleo_release_status(p_listing);
 if not (status_data->>'verified')::boolean or not (status_data->>'complete')::boolean or not (status_data->>'allowed')::boolean then raise exception 'release not eligible' using errcode='42501';end if;
 if status_data->>'state' in ('pending_internal','ready') then return status_data->>'state';end if;
 select * into d from nucleo.listing_details where listing_id=p_listing;
 select * into m from nucleo.organization_memberships where organization_id=l.organization_id and user_id=auth.uid() and state='active';
 select id into v from nucleo.professional_verifications where organization_id=l.organization_id and state='verified';
 if v is null or m.id is null then raise exception 'release not eligible' using errcode='42501';end if;
 mode_value:=case when status_data->>'mode'='direct' then 'ready' else 'pending_internal' end;
 -- Lock equal address keys to serialize candidate detection, without merging.
 perform pg_advisory_xact_lock(hashtextextended(nucleo.address_key(d),749));
 update nucleo.release_requests set state='stale' where listing_id=p_listing and state in ('pending_internal','ready');
 insert into nucleo.release_requests(organization_id,listing_id,requester_member_id,verification_id,listing_version,intake_revision,policy_event_count,state)
 values(l.organization_id,l.id,m.id,v,l.version,d.revision,(select count(*) from nucleo.permission_change_events e where e.organization_id=l.organization_id),mode_value) returning id into request_id;
 if mode_value='ready' then perform nucleo.flag_address_candidates(request_id);end if;
 return mode_value;
end $$;
create function public.nucleo_decide_release(p_id uuid,p_approve boolean,p_reason text)
returns text language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare r nucleo.release_requests%rowtype; d nucleo.listing_details%rowtype; release_listing uuid; next_state text;
begin
 select listing_id into release_listing from nucleo.release_requests where id=p_id;
 perform 1 from nucleo.listings where id=release_listing for update;
 select * into r from nucleo.release_requests where id=p_id for update;
 if not found or not nucleo.is_org_owner(r.organization_id) or exists(select 1 from nucleo.organization_memberships where id=r.requester_member_id and user_id=auth.uid()) then raise exception 'decision unavailable' using errcode='42501';end if;
 if r.state<>'pending_internal' or p_approve is null or p_reason is null or char_length(btrim(p_reason)) not between 3 and 500 then raise exception 'invalid decision' using errcode='22023';end if;
 next_state:=case when not nucleo.release_is_current(r) then 'stale' when p_approve then 'ready' else 'rejected' end;
 if next_state='ready' then select * into d from nucleo.listing_details where listing_id=r.listing_id;perform pg_advisory_xact_lock(hashtextextended(nucleo.address_key(d),749));end if;
 update nucleo.release_requests set state=next_state,decided_by=auth.uid(),decision_reason=btrim(p_reason),decided_at=now() where id=p_id;
 if next_state='ready' then perform nucleo.flag_address_candidates(p_id);end if;
 return next_state;
end $$;

create function public.nucleo_review_dashboard()
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
begin
 if not nucleo.is_platform_reviewer() then raise exception 'review unavailable' using errcode='42501';end if;
 return jsonb_build_object(
 'credentials',(select coalesce(jsonb_agg(to_jsonb(x) order by x.created_at desc),'[]'::jsonb) from
 (select v.id,o.public_name as organization,v.creci_number,v.uf,v.registration_kind,v.cnpj,v.state,v.created_at,
 not exists(select 1 from nucleo.organization_memberships m where m.organization_id=v.organization_id and m.user_id=auth.uid()) and v.submitted_by<>auth.uid() as can_review
 from nucleo.professional_verifications v join nucleo.organizations o on o.id=v.organization_id where v.state in ('pending','verified') order by v.created_at desc limit 100) x),
 'flags',(select coalesce(jsonb_agg(to_jsonb(x) order by x.created_at desc),'[]'::jsonb) from
 (select f.id,l.title,o.public_name as organization,cl.title as candidate_title,co.public_name as candidate_organization,f.created_at
 from nucleo.release_duplicate_flags f join nucleo.release_requests r on r.id=f.request_id join nucleo.release_requests cr on cr.id=f.candidate_request_id join nucleo.listings l on l.id=r.listing_id join nucleo.listings cl on cl.id=cr.listing_id join nucleo.organizations o on o.id=r.organization_id join nucleo.organizations co on co.id=cr.organization_id
 where r.state='ready' and cr.state='ready' and not exists(select 1 from nucleo.organization_memberships m where m.user_id=auth.uid() and m.organization_id in (r.organization_id,cr.organization_id)) and nucleo.release_is_current(r) and nucleo.release_is_current(cr) order by f.created_at desc limit 100) x));
end $$;
revoke all on function nucleo.is_platform_reviewer(),nucleo.address_key(nucleo.listing_details),nucleo.release_is_current(nucleo.release_requests),nucleo.flag_address_candidates(uuid) from public,anon,authenticated;
revoke all on function public.nucleo_is_reviewer(),public.nucleo_verification_status(uuid),public.nucleo_submit_verification(uuid,text,text,text),public.nucleo_review_verification(uuid,text,text,text),public.nucleo_release_status(uuid),public.nucleo_request_release(uuid),public.nucleo_decide_release(uuid,boolean,text),public.nucleo_review_dashboard() from public,anon,authenticated;
grant execute on function public.nucleo_is_reviewer(),public.nucleo_verification_status(uuid),public.nucleo_submit_verification(uuid,text,text,text),public.nucleo_review_verification(uuid,text,text,text),public.nucleo_release_status(uuid),public.nucleo_request_release(uuid),public.nucleo_decide_release(uuid,boolean,text),public.nucleo_review_dashboard() to authenticated;
commit;
