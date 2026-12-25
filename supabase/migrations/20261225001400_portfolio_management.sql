-- Operational inventory is distinct from canonical identity and publication.
begin;
alter table nucleo.listings
 add column availability text not null default 'available' check(availability in ('available','reserved','unavailable','sold','rented','archived')),
 add column portfolio_revision bigint not null default 0 check(portfolio_revision>=0);
create index listings_portfolio_idx on nucleo.listings(organization_id,availability,updated_at desc,id);

insert into nucleo.permission_definitions values ('listing.manage_owner','Consultar e editar proprietário do imóvel',false);

create table nucleo.listing_private_management (
 listing_id uuid primary key references nucleo.listings(id),
 owner_name text check(char_length(owner_name)<=180),
 owner_phone text check(char_length(owner_phone)<=40),
 owner_email text check(char_length(owner_email)<=254),
 acquisition_date date,
 exclusive boolean,
 "authorization" text check("authorization" in ('pending','verbal','written','expired')),
 commission_bps integer check(commission_bps between 0 and 10000),
 exclusivity_until date
);
create table nucleo.portfolio_change_requests (
 id uuid primary key default gen_random_uuid(),
 listing_id uuid not null references nucleo.listings(id),
 requester_member_id uuid not null references nucleo.organization_memberships(id),
 base_revision bigint not null,
 policy_event_count bigint not null,
 kind text not null check(kind in ('availability','assignment','terms')),
 payload jsonb not null,
 reason text not null check(char_length(btrim(reason)) between 3 and 500),
 state text not null default 'pending' check(state in ('pending','approved','rejected','stale')),
 decided_by uuid references auth.users(id),
 decision_reason text,
 created_at timestamptz not null default now(),
 decided_at timestamptz
);
create unique index portfolio_one_pending on nucleo.portfolio_change_requests(listing_id) where state='pending';
create table nucleo.portfolio_events (
 id uuid primary key default gen_random_uuid(),
 listing_id uuid not null references nucleo.listings(id),
 actor_id uuid not null references auth.users(id),
 kind text not null,
 reason text not null,
 details jsonb not null default '{}'::jsonb,
 occurred_at timestamptz not null default now()
);
create index portfolio_events_listing_recent on nucleo.portfolio_events(listing_id,occurred_at desc,id);
create index portfolio_requests_listing_recent on nucleo.portfolio_change_requests(listing_id,created_at desc,id);
alter table nucleo.listing_private_management enable row level security;
alter table nucleo.portfolio_change_requests enable row level security;
alter table nucleo.portfolio_events enable row level security;
revoke all on nucleo.listing_private_management,nucleo.portfolio_change_requests,nucleo.portfolio_events from public,anon,authenticated;

create function nucleo.portfolio_mode(p_listing uuid,p_action text)
returns text language sql stable security definer set search_path=pg_catalog,nucleo
as $$
 select coalesce((select p.approval_mode from nucleo.listings l join nucleo.organization_memberships m
 on m.organization_id=l.organization_id and m.user_id=auth.uid() and m.state='active'
 cross join lateral nucleo.get_listing_action_policy(l.organization_id,p_action) p
 where l.id=p_listing and nucleo.can_read_draft(l.id)
 and (p.effective_scope='organization' or (p.effective_scope='own' and m.id=l.created_by_membership_id) or (p.effective_scope='assigned' and m.id=l.assigned_membership_id))), 'denied');
$$;

create function nucleo.portfolio_action(p_kind text,p_payload jsonb)
returns text language sql immutable set search_path=pg_catalog
as $$ select case p_kind when 'owner' then 'listing.manage_owner' when 'terms' then 'listing.edit_terms' when 'assignment' then 'listing.transfer_assignment'
 when 'availability' then case p_payload->>'availability' when 'available' then 'listing.publish' when 'sold' then 'listing.mark_sold_rented' when 'rented' then 'listing.mark_sold_rented' when 'archived' then 'listing.archive' when 'reserved' then 'listing.pause' when 'unavailable' then 'listing.pause' end end; $$;

-- Explicit columns only; never persist arbitrary metadata as private or public content.
create function nucleo.validate_portfolio_change(p_listing uuid,p_kind text,p_payload jsonb)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare l nucleo.listings%rowtype; d nucleo.listing_private_management%rowtype;
begin
 select * into l from nucleo.listings where id=p_listing;
 if p_payload is null or jsonb_typeof(p_payload)<>'object' or octet_length(p_payload::text)>5000 then raise exception 'invalid management data' using errcode='22023';end if;
 if p_kind='availability' then
  if p_payload->>'availability' not in ('available','reserved','unavailable','sold','rented','archived') or p_payload->>'availability' is null or p_payload->>'availability'=l.availability
  or (p_payload->>'availability'='sold' and l.purpose<>'sale') or (p_payload->>'availability'='rented' and l.purpose<>'rent') then raise exception 'invalid status' using errcode='22023';end if;
 elsif p_kind='assignment' then
  if not exists(select 1 from nucleo.organization_memberships m where m.organization_id=l.organization_id and m.id=(p_payload->>'member_id')::uuid and m.state='active' and m.id<>l.assigned_membership_id) then raise exception 'member unavailable' using errcode='42501';end if;
 elsif p_kind in ('owner','terms') then
  d:=jsonb_populate_record(null::nucleo.listing_private_management,p_payload);
  if p_kind='owner' and (char_length(d.owner_name)>180 or char_length(d.owner_phone)>40 or char_length(d.owner_email)>254) then raise exception 'invalid owner' using errcode='22023';end if;
  if p_kind='terms' and (d.commission_bps not between 0 and 10000 or d."authorization" not in ('pending','verbal','written','expired') or (d.exclusivity_until is not null and d.exclusive is distinct from true)) then raise exception 'invalid terms' using errcode='22023';end if;
 else raise exception 'invalid action' using errcode='22023';end if;
end $$;

create function nucleo.apply_portfolio_change(p_listing uuid,p_kind text,p_payload jsonb,p_reason text)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare d nucleo.listing_private_management%rowtype; previous_status text; previous_member uuid; event_details jsonb:='{}'::jsonb;
begin
 perform nucleo.validate_portfolio_change(p_listing,p_kind,p_payload);
 if p_kind='availability' then
  select availability into previous_status from nucleo.listings where id=p_listing;
  event_details:=jsonb_build_object('before',previous_status,'after',p_payload->>'availability');
  update nucleo.listings set availability=p_payload->>'availability' where id=p_listing;
  -- Returning to available does not publish automatically: a fresh authorized
  -- publication request is needed, with current credentials/policy.
  update nucleo.release_requests set state='stale' where listing_id=p_listing and state in ('ready','pending_internal');
 elsif p_kind='assignment' then
  select assigned_membership_id into previous_member from nucleo.listings where id=p_listing;
  event_details:=jsonb_build_object('before',(select coalesce(p.display_name,'Membro') from nucleo.organization_memberships m left join nucleo.profiles p on p.user_id=m.user_id where m.id=previous_member),'after',(select coalesce(p.display_name,'Membro') from nucleo.organization_memberships m left join nucleo.profiles p on p.user_id=m.user_id where m.id=(p_payload->>'member_id')::uuid));
  update nucleo.listings set assigned_membership_id=(p_payload->>'member_id')::uuid where id=p_listing;
 elsif p_kind='owner' then
  d:=jsonb_populate_record(null::nucleo.listing_private_management,p_payload);
  insert into nucleo.listing_private_management(listing_id,owner_name,owner_phone,owner_email)
  values(p_listing,nullif(btrim(d.owner_name),''),nullif(btrim(d.owner_phone),''),nullif(btrim(d.owner_email),''))
  on conflict(listing_id) do update set owner_name=excluded.owner_name,owner_phone=excluded.owner_phone,owner_email=excluded.owner_email;
 elsif p_kind='terms' then
  d:=jsonb_populate_record(null::nucleo.listing_private_management,p_payload);
  insert into nucleo.listing_private_management(listing_id,acquisition_date,exclusive,"authorization",commission_bps,exclusivity_until)
  values(p_listing,d.acquisition_date,d.exclusive,d."authorization",d.commission_bps,d.exclusivity_until)
  on conflict(listing_id) do update set acquisition_date=excluded.acquisition_date,exclusive=excluded.exclusive,"authorization"=excluded."authorization",commission_bps=excluded.commission_bps,exclusivity_until=excluded.exclusivity_until;
 end if;
 update nucleo.listings set portfolio_revision=portfolio_revision+1,updated_at=now() where id=p_listing;
 insert into nucleo.portfolio_events(listing_id,actor_id,kind,reason,details) values(p_listing,auth.uid(),p_kind,btrim(p_reason),event_details);
end $$;

create function public.nucleo_portfolio_change(p_listing uuid,p_revision bigint,p_kind text,p_payload jsonb,p_reason text)
returns text language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare l nucleo.listings%rowtype; mode text; member uuid; payload jsonb;
begin
 select * into l from nucleo.listings where id=p_listing for update;
 if not found or not nucleo.can_read_draft(p_listing) then raise exception 'listing unavailable' using errcode='42501';end if;
 mode:=nucleo.portfolio_mode(p_listing,nucleo.portfolio_action(p_kind,p_payload));
 if mode not in ('direct','required') then raise exception 'action unavailable' using errcode='42501';end if;
 if p_revision is distinct from l.portfolio_revision or p_reason is null or char_length(btrim(p_reason)) not between 3 and 500 then raise exception 'stale or invalid request' using errcode='22023';end if;
 perform nucleo.validate_portfolio_change(p_listing,p_kind,p_payload);
 if p_kind='availability' then payload:=jsonb_build_object('availability',p_payload->>'availability');
 elsif p_kind='assignment' then payload:=jsonb_build_object('member_id',p_payload->>'member_id');
 elsif p_kind='terms' then payload:=jsonb_build_object('acquisition_date',p_payload->'acquisition_date','exclusive',p_payload->'exclusive','authorization',p_payload->'authorization','commission_bps',p_payload->'commission_bps','exclusivity_until',p_payload->'exclusivity_until');
 else payload:=jsonb_build_object('owner_name',p_payload->'owner_name','owner_phone',p_payload->'owner_phone','owner_email',p_payload->'owner_email');end if;
 if exists(select 1 from nucleo.portfolio_change_requests where listing_id=p_listing and state='pending') then raise exception 'pending change' using errcode='55000';end if;
 if mode='direct' then perform nucleo.apply_portfolio_change(p_listing,p_kind,payload,p_reason);return 'applied';end if;
 if p_kind='owner' then raise exception 'invalid owner workflow' using errcode='42501';end if;
 select m.id into member from nucleo.organization_memberships m where m.organization_id=l.organization_id and m.user_id=auth.uid() and m.state='active';
 insert into nucleo.portfolio_change_requests(listing_id,requester_member_id,base_revision,policy_event_count,kind,payload,reason)
 values(p_listing,member,l.portfolio_revision,(select count(*) from nucleo.permission_change_events where organization_id=l.organization_id),p_kind,payload,btrim(p_reason));
 return 'pending';
end $$;

create function public.nucleo_portfolio_decide(p_request uuid,p_approve boolean,p_reason text)
returns text language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare l nucleo.listings%rowtype; r nucleo.portfolio_change_requests%rowtype; outcome text;
begin
 select l0.* into l from nucleo.listings l0 join nucleo.portfolio_change_requests q on q.listing_id=l0.id where q.id=p_request for update of l0;
 if not found or not nucleo.is_org_owner(l.organization_id) then raise exception 'request unavailable' using errcode='42501';end if;
 select * into r from nucleo.portfolio_change_requests where id=p_request for update;
 if r.state<>'pending' or p_approve is null or p_reason is null or char_length(btrim(p_reason)) not between 3 and 500 then raise exception 'invalid decision' using errcode='22023';end if;
 if p_approve and exists(select 1 from nucleo.organization_memberships where id=r.requester_member_id and user_id=auth.uid()) then raise exception 'self approval forbidden' using errcode='42501';end if;
 if not p_approve then outcome:='rejected';
 elsif l.portfolio_revision<>r.base_revision or r.policy_event_count<>(select count(*) from nucleo.permission_change_events where organization_id=l.organization_id)
 or not exists(select 1 from nucleo.organization_memberships where id=r.requester_member_id and organization_id=l.organization_id and state='active') then outcome:='stale';
 else
  begin perform nucleo.apply_portfolio_change(l.id,r.kind,r.payload,p_reason);outcome:='approved';
  exception when invalid_parameter_value or insufficient_privilege or check_violation then outcome:='stale';end;
 end if;
 update nucleo.portfolio_change_requests set state=outcome,decided_by=auth.uid(),decision_reason=btrim(p_reason),decided_at=now() where id=p_request;
 return outcome;
end $$;

create function public.nucleo_portfolio_detail(p_listing uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare l nucleo.listings%rowtype; d nucleo.listing_private_management%rowtype; owner_access boolean; term_access boolean;
begin
 if not nucleo.can_read_draft(p_listing) then raise exception 'listing unavailable' using errcode='42501';end if;
 select * into l from nucleo.listings where id=p_listing;
 select * into d from nucleo.listing_private_management where listing_id=p_listing;
 owner_access:=nucleo.portfolio_mode(p_listing,'listing.manage_owner')='direct';
 term_access:=nucleo.portfolio_mode(p_listing,'listing.edit_terms') in ('direct','required');
 return jsonb_build_object('availability',l.availability,'revision',l.portfolio_revision,
 'assigned_id',l.assigned_membership_id,'assigned_name',(select coalesce(p.display_name,'Membro sem perfil') from nucleo.organization_memberships m left join nucleo.profiles p on p.user_id=m.user_id where m.id=l.assigned_membership_id),
 'modes',jsonb_build_object('available',nucleo.portfolio_mode(p_listing,'listing.publish'),'reserved',nucleo.portfolio_mode(p_listing,'listing.pause'),'unavailable',nucleo.portfolio_mode(p_listing,'listing.pause'),'sold',nucleo.portfolio_mode(p_listing,'listing.mark_sold_rented'),'rented',nucleo.portfolio_mode(p_listing,'listing.mark_sold_rented'),'archived',nucleo.portfolio_mode(p_listing,'listing.archive'),'assignment',nucleo.portfolio_mode(p_listing,'listing.transfer_assignment'),'terms',nucleo.portfolio_mode(p_listing,'listing.edit_terms'),'owner',nucleo.portfolio_mode(p_listing,'listing.manage_owner')),
 'owner',case when owner_access then jsonb_build_object('name',d.owner_name,'phone',d.owner_phone,'email',d.owner_email) else null end,
 'terms',case when term_access then jsonb_build_object('acquisition_date',d.acquisition_date,'exclusive',d.exclusive,'authorization',d."authorization",'commission_bps',d.commission_bps,'exclusivity_until',d.exclusivity_until) else null end,
 'members',case when nucleo.portfolio_mode(p_listing,'listing.transfer_assignment') in ('direct','required') then (select coalesce(jsonb_agg(jsonb_build_object('id',m.id,'name',coalesce(p.display_name,'Membro sem perfil')) order by p.display_name,m.id),'[]'::jsonb) from nucleo.organization_memberships m left join nucleo.profiles p on p.user_id=m.user_id where m.organization_id=l.organization_id and m.state='active') else '[]'::jsonb end,
 'pending',(select jsonb_build_object('id',r.id,'kind',r.kind,'reason',r.reason,'payload',r.payload,'can_decide',nucleo.is_org_owner(l.organization_id) and not exists(select 1 from nucleo.organization_memberships where id=r.requester_member_id and user_id=auth.uid())) from nucleo.portfolio_change_requests r where r.listing_id=p_listing and r.state='pending' and (nucleo.is_org_owner(l.organization_id) or exists(select 1 from nucleo.organization_memberships where id=r.requester_member_id and user_id=auth.uid()))),
 'has_pending',exists(select 1 from nucleo.portfolio_change_requests where listing_id=p_listing and state='pending'),
 'events',(select coalesce(jsonb_agg(to_jsonb(e) order by e.occurred_at desc,e.id),'[]'::jsonb) from (select e.id,e.kind,e.occurred_at,case when e.kind='owner' then 'Dados privados atualizados' when e.kind='terms' and not term_access then 'Condições comerciais atualizadas' else e.reason end as reason,coalesce(p.display_name,'Membro') as actor,e.details from nucleo.portfolio_events e left join nucleo.profiles p on p.user_id=e.actor_id where e.listing_id=p_listing
 union all select h.id,'price',h.occurred_at,concat('Valor alterado de ',h.previous_price_cents::numeric/100,' para ',h.new_price_cents::numeric/100,' BRL'),coalesce(p.display_name,'Membro'),'{}'::jsonb from nucleo.listing_price_history h left join nucleo.profiles p on p.user_id=h.actor_user_id where h.listing_id=p_listing order by occurred_at desc,id limit 50) e));
end $$;

revoke all on function nucleo.portfolio_mode(uuid,text),nucleo.portfolio_action(text,jsonb),nucleo.validate_portfolio_change(uuid,text,jsonb),nucleo.apply_portfolio_change(uuid,text,jsonb,text) from public,anon,authenticated;
revoke all on function public.nucleo_portfolio_change(uuid,bigint,text,jsonb,text),public.nucleo_portfolio_decide(uuid,boolean,text),public.nucleo_portfolio_detail(uuid) from public,anon,authenticated;
grant execute on function public.nucleo_portfolio_change(uuid,bigint,text,jsonb,text),public.nucleo_portfolio_decide(uuid,boolean,text),public.nucleo_portfolio_detail(uuid) to authenticated;
create or replace function nucleo.release_is_current(r nucleo.release_requests)
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$
 select exists(select 1 from nucleo.listings l join nucleo.listing_details d on d.listing_id=l.id
 join nucleo.professional_verifications v on v.id=r.verification_id and v.organization_id=l.organization_id
 join nucleo.organizations o on o.id=l.organization_id
 join nucleo.organization_memberships m on m.id=r.requester_member_id and m.organization_id=l.organization_id
 where not exists(select 1 from nucleo.listing_moderation_blocks b where b.listing_id=l.id) and l.availability='available' and l.id=r.listing_id and l.organization_id=r.organization_id and l.version=r.listing_version and d.revision=r.intake_revision
 and v.state='verified' and o.state='active' and m.state='active'
 and r.policy_event_count=(select count(*) from nucleo.permission_change_events e where e.organization_id=r.organization_id));
$$;

create or replace function public.nucleo_release_status(p_listing uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare l nucleo.listings%rowtype; m nucleo.organization_memberships%rowtype; r nucleo.release_requests%rowtype; scope_value text; mode_value text; eligible boolean; allowed boolean;
begin
 if not nucleo.can_read_draft(p_listing) then raise exception 'draft unavailable' using errcode='42501';end if;
 select * into l from nucleo.listings where id=p_listing;
 select * into m from nucleo.organization_memberships where organization_id=l.organization_id and user_id=auth.uid() and state='active';
 select effective_scope,approval_mode into scope_value,mode_value from nucleo.get_listing_action_policy(l.organization_id,'listing.publish');
 allowed:=coalesce(mode_value in ('direct','required') and (scope_value='organization' or (scope_value='own' and m.id=l.created_by_membership_id) or (scope_value='assigned' and m.id=l.assigned_membership_id)),false);
 if l.availability<>'available' or exists(select 1 from nucleo.listing_moderation_blocks where listing_id=p_listing) then allowed:=false;end if;
 eligible:=exists(select 1 from nucleo.professional_verifications v join nucleo.organizations o on o.id=v.organization_id where v.organization_id=l.organization_id and v.state='verified' and o.state='active');
 select * into r from nucleo.release_requests where listing_id=p_listing order by case when state in ('pending_internal','ready') then 0 else 1 end,created_at desc,id desc limit 1;
 return jsonb_build_object('verified',eligible,'complete',exists(select 1 from nucleo.listing_details where listing_id=p_listing),
 'allowed',allowed,'mode',mode_value,'state',case when exists(select 1 from nucleo.listing_moderation_blocks where listing_id=p_listing) then 'moderated' when l.availability<>'available' then 'inactive' when r.state in ('pending_internal','ready') and not nucleo.release_is_current(r) then 'stale' else coalesce(r.state,'none') end,
 'request_id',r.id,'can_decide',coalesce(r.state='pending_internal' and nucleo.release_is_current(r) and m.role_key='owner' and r.requester_member_id<>m.id,false));
end $$;

-- Price changes are already validated by direct/approval RPCs. Refresh only
-- a ready release bound to the previous version, never pending or stale ones.
create function nucleo.refresh_public_price()
returns trigger language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
begin
 if new.version<>old.version and new.price_cents<>old.price_cents then
  update nucleo.release_requests r set listing_version=new.version
  where r.listing_id=new.id and r.state='ready' and r.listing_version=old.version
    and r.policy_event_count=(select count(*) from nucleo.permission_change_events where organization_id=new.organization_id)
    and exists(select 1 from nucleo.listing_details d where d.listing_id=new.id and d.revision=r.intake_revision);
 end if;
 return new;
end $$;
create trigger refresh_public_price_after_update after update of price_cents on nucleo.listings for each row execute function nucleo.refresh_public_price();

-- Content edits synchronize only a current ready release. Pending requests
-- stay revision-bound. Identity/address changes require a fresh publication.
create function nucleo.refresh_public_intake()
returns trigger language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare rid uuid;
begin
 update nucleo.release_requests r set intake_revision=new.revision
 where r.listing_id=new.listing_id and r.state='ready' and r.intake_revision=old.revision
 and nucleo.address_key(new)=nucleo.address_key(old) and new.postal_code is not distinct from old.postal_code
 and r.listing_version=(select version from nucleo.listings where id=new.listing_id)
 and r.policy_event_count=(select count(*) from nucleo.permission_change_events where organization_id=r.organization_id)
 returning r.id into rid;
 if rid is not null then
  perform pg_advisory_xact_lock(hashtextextended(nucleo.address_key(new),749));
  perform nucleo.sync_public_listing_group(rid);
  perform nucleo.flag_address_candidates(rid);
 end if;
 if auth.uid() is not null then insert into nucleo.portfolio_events(listing_id,actor_id,kind,reason) values(new.listing_id,auth.uid(),'content','Informações da ficha atualizadas');end if;
 return new;
end $$;
create trigger refresh_public_intake_after_update after update on nucleo.listing_details for each row execute function nucleo.refresh_public_intake();
revoke all on function nucleo.refresh_public_price(),nucleo.refresh_public_intake() from public,anon,authenticated;

-- Server-side filters and pagination: all records remain accessible, no
-- permanent 50-item business limit. User-specific visibility is enforced.
create function public.nucleo_portfolio_search(p_org uuid,p_query text default '',p_purpose text default null,p_category text default null,p_availability text default null,p_member uuid default null,p_min bigint default null,p_max bigint default null,p_page integer default 1)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
begin
 if not nucleo.is_active_member(p_org) then raise exception 'workspace unavailable' using errcode='42501';end if;
 if char_length(coalesce(p_query,''))>200 or p_page is null or p_page<1 or p_page>1000000 or p_min<0 or p_max<0 or p_min>p_max
 or (p_purpose is not null and p_purpose not in ('sale','rent')) or (p_category is not null and p_category not in ('apartment','house','townhouse','land','commercial','rural','other'))
 or (p_availability is not null and p_availability not in ('available','reserved','unavailable','sold','rented','archived')) then raise exception 'invalid filters' using errcode='22023';end if;
 return (with visible as (
 select l.id,l.title,l.purpose,p.category,l.price_cents,l.version,l.updated_at,l.availability,l.assigned_membership_id as assigned_id,coalesce(pr.display_name,'Membro sem perfil') as assigned_name,
 d.neighborhood,d.city,d.uf
 from nucleo.listings l join nucleo.canonical_properties p on p.id=l.property_id left join nucleo.listing_details d on d.listing_id=l.id
 join nucleo.organization_memberships m on m.id=l.assigned_membership_id left join nucleo.profiles pr on pr.user_id=m.user_id
 where l.organization_id=p_org and nucleo.can_read_draft(l.id)
 ), filtered as (
 select * from visible where (coalesce(p_query,'')='' or position(nucleo.public_fold(btrim(p_query)) in nucleo.public_fold(title||' '||coalesce(neighborhood,'')||' '||coalesce(city,'')))>0)
 and (p_purpose is null or purpose=p_purpose) and (p_category is null or category=p_category) and (p_availability is null or availability=p_availability)
 and (p_member is null or assigned_id=p_member) and (p_min is null or price_cents>=p_min) and (p_max is null or price_cents<=p_max)
 ), page as (select * from filtered order by updated_at desc,id offset (p_page-1)*30 limit 30),
 page_data as (select page.*,
 case when exists(select 1 from nucleo.listing_moderation_blocks b where b.listing_id=page.id) then 'moderated'
 when exists(select 1 from nucleo.public_eligible_offers e where e.listing_id=page.id) then 'published'
 when exists(select 1 from nucleo.release_requests r where r.listing_id=page.id and r.state='pending_internal' and nucleo.release_is_current(r)) then 'pending_internal' else 'draft' end as publication_state,
 nucleo.portfolio_mode(page.id,'listing.edit_price') in ('direct','required') as can_edit,nucleo.portfolio_mode(page.id,'listing.edit_price') as edit_mode,
 exists(select 1 from nucleo.listing_price_requests r where r.listing_id=page.id and r.state='pending') as pending,
 exists(select 1 from nucleo.portfolio_change_requests r where r.listing_id=page.id and r.state='pending') as management_pending
 from page)
 select jsonb_build_object('total',(select count(*) from filtered),'items',(select coalesce(jsonb_agg(to_jsonb(page_data) order by updated_at desc,id),'[]'::jsonb) from page_data),
 'members',(select coalesce(jsonb_agg(to_jsonb(x) order by x.name,x.id),'[]'::jsonb) from (select distinct assigned_id as id,assigned_name as name from visible) x),
 'counts',(select coalesce(jsonb_object_agg(availability,n),'{}'::jsonb) from (select availability,count(*) n from visible group by availability) x)));
end $$;
revoke all on function public.nucleo_portfolio_search(uuid,text,text,text,text,uuid,bigint,bigint,integer) from public,anon,authenticated;
grant execute on function public.nucleo_portfolio_search(uuid,text,text,text,text,uuid,bigint,bigint,integer) to authenticated;

-- Photo preferences reference storage object IDs, not reusable slot names.
create table nucleo.listing_photo_preferences(
 listing_id uuid primary key references nucleo.listings(id),
 photo_ids uuid[] not null check(cardinality(photo_ids)<=25)
);
alter table nucleo.listing_photo_preferences enable row level security;
revoke all on nucleo.listing_photo_preferences from public,anon,authenticated;
create function public.nucleo_photo_order(p_listing uuid)
returns text[] language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
begin
 if not nucleo.can_read_draft(p_listing) then raise exception 'listing unavailable' using errcode='42501';end if;
 return (select coalesce(array_agg(split_part(s.name,'/',2) order by coalesce(array_position(p.photo_ids,s.id),100+split_part(s.name,'/',2)::int),s.name),'{}'::text[])
 from storage.objects s left join nucleo.listing_photo_preferences p on p.listing_id=p_listing
 where s.bucket_id='nucleo-draft-photos' and s.name like p_listing::text||'/%' and s.name ~ '^[0-9a-f-]{36}/(0[1-9]|1[0-9]|2[0-5])$');
end $$;
create function public.nucleo_set_photo_order(p_listing uuid,p_expected text[],p_slots text[])
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare current_order text[]; ids uuid[];
begin
 if not nucleo.can_edit_draft_content(p_listing) then raise exception 'listing unavailable' using errcode='42501';end if;
 perform 1 from nucleo.listings where id=p_listing for update;
 if not nucleo.can_edit_draft_content(p_listing) then raise exception 'listing unavailable' using errcode='42501';end if;
 current_order:=public.nucleo_photo_order(p_listing);
 if p_expected is distinct from current_order or p_slots is null or cardinality(p_slots)<>cardinality(current_order) or cardinality(p_slots)>25
 or (select array_agg(x order by x) from unnest(p_slots) x) is distinct from (select array_agg(x order by x) from unnest(current_order) x)
 then raise exception 'stale or invalid photo order' using errcode='22023';end if;
 select coalesce(array_agg(s.id order by a.pos),'{}'::uuid[]) into ids from unnest(p_slots) with ordinality a(slot,pos)
 join storage.objects s on s.bucket_id='nucleo-draft-photos' and s.name=p_listing::text||'/'||a.slot;
 if cardinality(ids)<>cardinality(p_slots) then raise exception 'stale photos' using errcode='22023';end if;
 insert into nucleo.listing_photo_preferences(listing_id,photo_ids) values(p_listing,ids)
 on conflict(listing_id) do update set photo_ids=excluded.photo_ids;
 insert into nucleo.portfolio_events(listing_id,actor_id,kind,reason) values(p_listing,auth.uid(),'photos','Ordem e capa das fotografias atualizadas');
end $$;
revoke all on function public.nucleo_photo_order(uuid),public.nucleo_set_photo_order(uuid,text[],text[]) from public,anon,authenticated;
grant execute on function public.nucleo_photo_order(uuid),public.nucleo_set_photo_order(uuid,text[],text[]) to authenticated;
create or replace view nucleo.public_photo_assets as
 select o.group_id,o.purpose,o.listing_id,o.advertiser_id,s.id as photo_id,s.name as object_name,split_part(s.name,'/',2) as slot,
 row_number() over(partition by o.listing_id order by coalesce(array_position(pref.photo_ids,s.id),100+split_part(s.name,'/',2)::int),s.id) as photo_rank
 from nucleo.public_eligible_offers o
 join storage.objects s on s.bucket_id='nucleo-draft-photos' and s.name like o.listing_id::text||'/%' and s.name ~ '^[0-9a-f-]{36}/(0[1-9]|1[0-9]|2[0-5])$'
 left join nucleo.listing_photo_preferences pref on pref.listing_id=o.listing_id;
create or replace function nucleo.public_cover_photo(p_group uuid,p_purpose text)
returns uuid language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select photo_id from nucleo.public_photo_assets where group_id=p_group and purpose=p_purpose order by photo_rank,photo_id limit 1; $$;
create or replace function public.nucleo_public_property(p_group uuid,p_purpose text)
returns jsonb language sql stable security definer set search_path=pg_catalog,nucleo
as $$
 with offers as (select * from nucleo.public_eligible_offers where group_id=p_group and purpose=p_purpose),
 grouped as (
 select group_id as id,purpose,category,min(neighborhood) as neighborhood,min(city) as city,min(uf) as uf,
 case when min(bedrooms)=max(bedrooms) then min(bedrooms) else null end as bedrooms,
 case when min(parking)=max(parking) then min(parking) else null end as parking,
 case when min(area_m2)=max(area_m2) then min(area_m2) else null end as area,
 min(price_cents) as price_cents,count(*) as advertiser_count,max(released_at) as released_at
 from offers group by group_id,purpose,category
 )
 select to_jsonb(grouped)||jsonb_build_object(
 'cover_photo',nucleo.public_cover_photo(grouped.id,grouped.purpose),
 'offers',(select jsonb_agg(jsonb_build_object('id',advertiser_id,'name',advertiser_name,'price_cents',price_cents,
 'title',title,'description',description,'features',features,'bedrooms',bedrooms,'parking',parking,'area',area_m2,'suites',suites,'bathrooms',bathrooms,'total_area_m2',total_area_m2,
 'condo_cents',condo_cents,'iptu_annual_cents',iptu_annual_cents,'furnishing',furnishing,'condition',condition,'occupancy',occupancy,
 'photos',(select coalesce(jsonb_agg(a.photo_id order by a.photo_rank,a.slot,a.photo_id),'[]'::jsonb) from nucleo.public_photo_assets a where a.listing_id=offers.listing_id))
 order by advertiser_name,advertiser_id) from offers)) from grouped;
$$;

commit;
