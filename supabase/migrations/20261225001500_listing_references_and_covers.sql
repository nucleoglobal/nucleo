-- Stable professional reference per listing; not a canonical property identifier.
begin;
lock table nucleo.organizations, nucleo.listings in share row exclusive mode;
create table nucleo.organization_listing_sequences (
 organization_id uuid primary key references nucleo.organizations(id),
 prefix text not null unique check(prefix ~ '^[A-Z]{3,}$'),
 last_number bigint not null default 0 check(last_number>=0)
);
alter table nucleo.organization_listing_sequences enable row level security;
revoke all on nucleo.organization_listing_sequences from public,anon,authenticated;

create function nucleo.allocate_listing_prefix(p_org uuid,p_name text)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare base text; candidate text; suffix bigint:=0; n bigint; letters text;
begin
 base:=left(regexp_replace(upper(nucleo.public_fold(p_name)),'[^A-Z]','','g'),3);
 if length(base)<3 then base:=rpad(base,3,'X');end if;
 candidate:=base;
 loop
  insert into nucleo.organization_listing_sequences(organization_id,prefix) values(p_org,candidate)
  on conflict do nothing;
  if found or exists(select 1 from nucleo.organization_listing_sequences where organization_id=p_org) then return;end if;
  suffix:=suffix+1;
  n:=suffix; letters:='';
  while n>0 loop
   n:=n-1; letters:=chr(65+(n%26)::int)||letters; n:=n/26;
  end loop;
  candidate:=base||letters;
 end loop;
end $$;
create function nucleo.assign_org_listing_prefix()
returns trigger language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin perform nucleo.allocate_listing_prefix(new.id,new.public_name);return new;end $$;
create function nucleo.format_listing_reference(p_prefix text,p_number bigint)
returns text language sql immutable set search_path=pg_catalog
as $$ select p_prefix||'-'||case when p_number<10 then '0' else '' end||p_number::text; $$;
do $$ declare o record;begin
 for o in select id,public_name from nucleo.organizations order by created_at,id loop
  perform nucleo.allocate_listing_prefix(o.id,o.public_name);
 end loop;
end $$;
create trigger organization_listing_prefix after insert on nucleo.organizations
 for each row execute function nucleo.assign_org_listing_prefix();

alter table nucleo.listings add column reference_code text;
-- Deterministic backfill, including private, archived and published listings.
with ranked as (
 select id,organization_id,row_number() over(partition by organization_id order by created_at,id) as n
 from nucleo.listings
)
update nucleo.listings l set reference_code=nucleo.format_listing_reference(s.prefix,r.n)
from ranked r join nucleo.organization_listing_sequences s using(organization_id)
where l.id=r.id;
update nucleo.organization_listing_sequences s set last_number=c.n
from (select organization_id,count(*) n from nucleo.listings group by organization_id) c
where c.organization_id=s.organization_id;
alter table nucleo.listings alter column reference_code set not null;
alter table nucleo.listings add constraint listings_reference_unique unique(reference_code);
alter table nucleo.listings add constraint listings_reference_format check(reference_code ~ '^[A-Z]{3,}-[0-9]{2,}$');

create function nucleo.assign_listing_reference()
returns trigger language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare p text; n bigint;
begin
 -- Row lock through UPDATE serializes simultaneous creations in the same organization.
 update nucleo.organization_listing_sequences set last_number=last_number+1
 where organization_id=new.organization_id returning prefix,last_number into p,n;
 if not found then raise exception 'organization reference unavailable' using errcode='55000';end if;
 new.reference_code:=nucleo.format_listing_reference(p,n);
 return new;
end $$;
create trigger listing_reference_on_insert before insert on nucleo.listings
 for each row execute function nucleo.assign_listing_reference();
create function nucleo.protect_listing_reference()
returns trigger language plpgsql set search_path=pg_catalog
as $$ begin
 if new.reference_code is distinct from old.reference_code or new.organization_id is distinct from old.organization_id then
 raise exception 'listing reference is immutable' using errcode='22023';end if;
 return new;
end $$;
create trigger listing_reference_immutable before update on nucleo.listings
 for each row execute function nucleo.protect_listing_reference();
revoke all on function nucleo.allocate_listing_prefix(uuid,text),nucleo.assign_org_listing_prefix(),nucleo.format_listing_reference(text,bigint),nucleo.assign_listing_reference(),nucleo.protect_listing_reference() from public,anon,authenticated;

create or replace function public.nucleo_portfolio_search(p_org uuid,p_query text default '',p_purpose text default null,p_category text default null,p_availability text default null,p_member uuid default null,p_min bigint default null,p_max bigint default null,p_page integer default 1)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
begin
 if not nucleo.is_active_member(p_org) then raise exception 'workspace unavailable' using errcode='42501';end if;
 if char_length(coalesce(p_query,''))>200 or p_page is null or p_page<1 or p_page>1000000 or p_min<0 or p_max<0 or p_min>p_max
 or (p_purpose is not null and p_purpose not in ('sale','rent')) or (p_category is not null and p_category not in ('apartment','house','townhouse','land','commercial','rural','other'))
 or (p_availability is not null and p_availability not in ('available','reserved','unavailable','sold','rented','archived')) then raise exception 'invalid filters' using errcode='22023';end if;
 return (with visible as (
 select l.id,l.reference_code,l.title,l.purpose,p.category,l.price_cents,l.version,l.updated_at,l.availability,l.assigned_membership_id as assigned_id,coalesce(pr.display_name,'Membro sem perfil') as assigned_name,
 d.neighborhood,d.city,d.uf
 from nucleo.listings l join nucleo.canonical_properties p on p.id=l.property_id left join nucleo.listing_details d on d.listing_id=l.id
 join nucleo.organization_memberships m on m.id=l.assigned_membership_id left join nucleo.profiles pr on pr.user_id=m.user_id
 where l.organization_id=p_org and nucleo.can_read_draft(l.id)
 ), filtered as (
 select * from visible where (btrim(coalesce(p_query,''))='' or (regexp_replace(upper(btrim(p_query)), '[[:space:]-]', '', 'g') = replace(reference_code,'-','')) or position(nucleo.public_fold(btrim(p_query)) in nucleo.public_fold(title||' '||coalesce(neighborhood,'')||' '||coalesce(city,'')))>0)
 and (p_purpose is null or purpose=p_purpose) and (p_category is null or category=p_category) and (p_availability is null or availability=p_availability)
 and (p_member is null or assigned_id=p_member) and (p_min is null or price_cents>=p_min) and (p_max is null or price_cents<=p_max)
 ), page as (select * from filtered order by updated_at desc,id offset (p_page-1)*30 limit 30),
 page_data as (select page.*,
 (public.nucleo_photo_order(page.id))[1] as cover_slot,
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

create or replace function public.nucleo_listing_intake(p_listing uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
begin
 if not nucleo.can_read_draft(p_listing) then raise exception 'draft unavailable' using errcode='42501';end if;
 return (select jsonb_build_object('id',l.id,'reference_code',l.reference_code,'title',l.title,'organization_id',l.organization_id,'category',p.category,'purpose',l.purpose,'price_cents',l.price_cents,'can_edit',nucleo.can_edit_draft_content(l.id),'details',to_jsonb(d))
 from nucleo.listings l join nucleo.canonical_properties p on p.id=l.property_id left join nucleo.listing_details d on d.listing_id=l.id where l.id=p_listing);
end $$;

commit;
