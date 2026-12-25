-- First inventory slice: PRIVATE drafts only. Publication, address, photos,
-- deduplication and verified-CRECI checks are later modules.
begin;
create table nucleo.canonical_properties (
  id uuid primary key default gen_random_uuid(),
  category text not null check (category in ('apartment','house','townhouse','land','commercial','rural','other')),
  identity_state text not null default 'provisional' check (identity_state in ('provisional','matched','review_required')),
  created_at timestamptz not null default now()
);
create table nucleo.listings (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references nucleo.organizations(id),
  property_id uuid not null references nucleo.canonical_properties(id),
  created_by_membership_id uuid not null,
  assigned_membership_id uuid not null,
  purpose text not null check (purpose in ('sale','rent')),
  title text not null check (char_length(btrim(title)) between 3 and 180),
  price_cents bigint not null check (price_cents > 0 and price_cents <= 9007199254740991),
  currency text not null default 'BRL' check (currency='BRL'),
  state text not null default 'draft' check (state='draft'),
  version bigint not null default 1 check (version > 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(organization_id,id),
  foreign key(organization_id,created_by_membership_id) references nucleo.organization_memberships(organization_id,id),
  foreign key(organization_id,assigned_membership_id) references nucleo.organization_memberships(organization_id,id)
);
create index listings_org_state_idx on nucleo.listings(organization_id,state,created_at);
create index listings_property_idx on nucleo.listings(property_id);

create table nucleo.listing_price_history (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  listing_id uuid not null,
  previous_price_cents bigint not null check(previous_price_cents > 0),
  new_price_cents bigint not null check(new_price_cents > 0),
  listing_version bigint not null,
  actor_user_id uuid not null references auth.users(id),
  occurred_at timestamptz not null default now(),
  foreign key(organization_id,listing_id) references nucleo.listings(organization_id,id),
  unique(listing_id,listing_version)
);
create table nucleo.listing_price_requests (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  listing_id uuid not null,
  requester_membership_id uuid not null,
  old_price_cents bigint not null check(old_price_cents > 0),
  proposed_price_cents bigint not null check(proposed_price_cents > 0 AND proposed_price_cents <= 9007199254740991),
  base_version bigint not null,
  policy_event_count bigint not null check(policy_event_count >= 0),
  reason text not null check(char_length(btrim(reason)) between 3 and 500),
  state text not null default 'pending' check(state in ('pending','approved','rejected','stale')),
  decided_by uuid references auth.users(id),
  decision_reason text,
  decided_at timestamptz,
  created_at timestamptz not null default now(),
  foreign key(organization_id,listing_id) references nucleo.listings(organization_id,id),
  foreign key(organization_id,requester_membership_id) references nucleo.organization_memberships(organization_id,id)
);
create unique index one_pending_price_request on nucleo.listing_price_requests(listing_id) where state='pending';

-- Private listing visibility. Defined direct against tables as privileged helper
-- (no recursive policy), restricted to current authenticated user.
create function nucleo.can_read_draft(target_listing uuid)
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$
 select exists(
   select 1 from nucleo.listings l
   join nucleo.organizations o on o.id=l.organization_id
   join nucleo.organization_memberships m on m.organization_id=l.organization_id
   where l.id=target_listing and m.user_id=auth.uid() and m.state='active' and o.state in ('pending','active')
     and (m.role_key in ('owner','administrator') or m.id=l.created_by_membership_id or m.id=l.assigned_membership_id)
 );
$$;
create function nucleo.can_read_property(target_property uuid)
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$
 select exists(select 1 from nucleo.listings l where l.property_id=target_property and nucleo.can_read_draft(l.id));
$$;

-- Draft creation is private and never implies a verified credential or live offer.
-- A provisional property is created until the future deduplication workflow resolves it.
create function nucleo.create_listing_draft(p_org uuid,p_category text,p_purpose text,p_title text,p_price_cents bigint)
returns uuid language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare
  member_id uuid;
  scope_value text;
  new_property uuid;
  new_listing uuid;
begin
  select m.id into member_id from nucleo.organization_memberships m where m.organization_id=p_org and m.user_id=auth.uid() and m.state='active';
  select d.effective_scope into scope_value from nucleo.get_listing_action_policy(p_org,'listing.create') d;
  if member_id is null or coalesce(scope_value,'none') not in ('own','assigned','organization') then raise exception 'not authorized to create draft' using errcode='42501'; end if;
  if p_category is null or p_category not in ('apartment','house','townhouse','land','commercial','rural','other')
     or p_purpose is null or p_purpose not in ('sale','rent')
     or p_title is null or char_length(btrim(p_title)) not between 3 and 180
     or p_price_cents is null or p_price_cents not between 1 and 9007199254740991 then
     raise exception 'invalid draft' using errcode='22023';
  end if;
  insert into nucleo.canonical_properties(category) values(p_category) returning id into new_property;
  insert into nucleo.listings(organization_id,property_id,created_by_membership_id,assigned_membership_id,purpose,title,price_cents)
    values(p_org,new_property,member_id,member_id,p_purpose,btrim(p_title),p_price_cents) returning id into new_listing;
  return new_listing;
end $$;

-- Price permission is bound to the actual draft object, not only org.
-- 'team' remains fail-closed until the team membership model exists.
create function nucleo.change_draft_price(p_listing uuid,p_base_version bigint,p_price_cents bigint,p_reason text)
returns table(outcome text, request_id uuid)
language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare
  target nucleo.listings%rowtype;
  member_id uuid;
  scope_value text;
  mode_value text;
  new_request uuid;
begin
  select l.* into target from nucleo.listings l where l.id=p_listing for update;
  if not found or not nucleo.is_active_member(target.organization_id) then raise exception 'draft not available' using errcode='42501'; end if;
  select m.id into member_id from nucleo.organization_memberships m where m.organization_id=target.organization_id and m.user_id=auth.uid() and m.state='active';
  select d.effective_scope,d.approval_mode into scope_value,mode_value from nucleo.get_listing_action_policy(target.organization_id,'listing.edit_price') d;
  if scope_value is null or scope_value='none' or mode_value='denied' or
    not (scope_value='organization' or (scope_value='own' and target.created_by_membership_id=member_id) or (scope_value='assigned' and target.assigned_membership_id=member_id)) then
    raise exception 'price edit not authorized' using errcode='42501';
  end if;
  if p_price_cents is null or p_price_cents not between 1 and 9007199254740991 or p_price_cents=target.price_cents
     or p_base_version is distinct from target.version
     or p_reason is null or char_length(btrim(p_reason)) not between 3 and 500 then
     raise exception 'invalid or stale price change' using errcode='22023';
  end if;
  if exists(select 1 from nucleo.listing_price_requests r where r.listing_id=target.id and r.state='pending') then
    raise exception 'pending request exists' using errcode='55000';
  end if;
  if mode_value='direct' then
    update nucleo.listings set price_cents=p_price_cents,version=version+1,updated_at=now() where id=target.id;
    insert into nucleo.listing_price_history(organization_id,listing_id,previous_price_cents,new_price_cents,listing_version,actor_user_id)
      values(target.organization_id,target.id,target.price_cents,p_price_cents,target.version+1,auth.uid());
    return query select 'applied'::text,null::uuid; return;
  end if;
  if mode_value <> 'required' then raise exception 'invalid approval policy' using errcode='42501'; end if;
  insert into nucleo.listing_price_requests(organization_id,listing_id,requester_membership_id,old_price_cents,proposed_price_cents,base_version,policy_event_count,reason)
    values(target.organization_id,target.id,member_id,target.price_cents,p_price_cents,target.version,
      (select count(*) from nucleo.permission_change_events e where e.organization_id=target.organization_id),btrim(p_reason))
    returning id into new_request;
  return query select 'pending'::text,new_request;
end $$;

-- First approval implementation: verified active organization owner, not
-- self-approval. Delegated approvers will use explicit permissions later.
create function nucleo.decide_price_request(p_request uuid,p_approve boolean,p_reason text)
returns text language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare
  request_row nucleo.listing_price_requests%rowtype;
  target nucleo.listings%rowtype;
  requester_user uuid;
begin
  -- Lock listing first to match change_draft_price lock ordering.
  select l.* into target from nucleo.listings l
    join nucleo.listing_price_requests r on r.listing_id=l.id
    where r.id=p_request for update of l;
  if not found or not nucleo.is_org_owner(target.organization_id) then raise exception 'request unavailable' using errcode='42501'; end if;
  select r.* into request_row from nucleo.listing_price_requests r where r.id=p_request for update;
  if request_row.state <> 'pending' or p_approve is null or p_reason is null or char_length(btrim(p_reason)) not between 3 and 500
    then raise exception 'invalid decision' using errcode='22023'; end if;
  select m.user_id into requester_user from nucleo.organization_memberships m where m.id=request_row.requester_membership_id and m.organization_id=request_row.organization_id and m.state='active';
  if p_approve and requester_user=auth.uid() then raise exception 'self approval forbidden' using errcode='42501'; end if;
  if not p_approve then
    update nucleo.listing_price_requests set state='rejected',decided_by=auth.uid(),decision_reason=btrim(p_reason),decided_at=now() where id=p_request;
    return 'rejected';
  end if;
  if requester_user is null or target.version<>request_row.base_version or target.price_cents<>request_row.old_price_cents
    or request_row.policy_event_count<>(select count(*) from nucleo.permission_change_events e where e.organization_id=target.organization_id) then
    update nucleo.listing_price_requests set state='stale',decided_by=auth.uid(),decision_reason='Requester, version or approval policy changed',decided_at=now() where id=p_request;
    return 'stale';
  end if;
  update nucleo.listings set price_cents=request_row.proposed_price_cents,version=version+1,updated_at=now() where id=target.id;
  insert into nucleo.listing_price_history(organization_id,listing_id,previous_price_cents,new_price_cents,listing_version,actor_user_id)
    values(target.organization_id,target.id,target.price_cents,request_row.proposed_price_cents,target.version+1,auth.uid());
  update nucleo.listing_price_requests set state='approved',decided_by=auth.uid(),decision_reason=btrim(p_reason),decided_at=now() where id=p_request;
  return 'approved';
end $$;

alter table nucleo.canonical_properties enable row level security;
alter table nucleo.listings enable row level security;
alter table nucleo.listing_price_history enable row level security;
alter table nucleo.listing_price_requests enable row level security;
revoke all on nucleo.canonical_properties,nucleo.listings,nucleo.listing_price_history,nucleo.listing_price_requests from public,anon,authenticated;
grant select on nucleo.canonical_properties,nucleo.listings,nucleo.listing_price_history,nucleo.listing_price_requests to authenticated;
revoke execute on function nucleo.can_read_draft(uuid),nucleo.can_read_property(uuid),nucleo.create_listing_draft(uuid,text,text,text,bigint),nucleo.change_draft_price(uuid,bigint,bigint,text),nucleo.decide_price_request(uuid,boolean,text) from public,anon;
grant execute on function nucleo.can_read_draft(uuid),nucleo.can_read_property(uuid),nucleo.create_listing_draft(uuid,text,text,text,bigint),nucleo.change_draft_price(uuid,bigint,bigint,text),nucleo.decide_price_request(uuid,boolean,text) to authenticated;
create policy drafts_read on nucleo.listings for select to authenticated using(nucleo.can_read_draft(id));
create policy properties_read on nucleo.canonical_properties for select to authenticated using(nucleo.can_read_property(id));
create policy price_history_read on nucleo.listing_price_history for select to authenticated using(nucleo.can_read_draft(listing_id));
create policy price_requests_read on nucleo.listing_price_requests for select to authenticated using(nucleo.can_read_draft(listing_id));
commit;
