-- Live local public projection derived from eligible releases, not a second inventory.
begin;
create table nucleo.public_property_groups (
 id uuid primary key default gen_random_uuid(),
 private_match_key text not null unique,
 created_at timestamptz not null default now()
);
create table nucleo.public_listing_group_links (
 listing_id uuid primary key references nucleo.listings(id),
 group_id uuid not null references nucleo.public_property_groups(id),
 release_id uuid not null references nucleo.release_requests(id)
);
create index public_listing_group_id_idx on nucleo.public_listing_group_links(group_id);
create index if not exists permission_change_events_org_idx on nucleo.permission_change_events(organization_id);
alter table nucleo.public_property_groups enable row level security;
alter table nucleo.public_listing_group_links enable row level security;
revoke all on nucleo.public_property_groups,nucleo.public_listing_group_links from public,anon,authenticated;

-- Use exact, conservatively defined address keys. Missing unit information in
-- apartment/commercial/sobrado inventory never implies that two units are equal.
create function nucleo.public_match_key(p_listing uuid)
returns text language sql stable security definer set search_path=pg_catalog,nucleo
as $$
 select case when d.postal_code is not null and d.street_number ~ '[0-9]'
 and (p.category in ('house','land') or (p.category in ('apartment','townhouse','commercial') and d.complement ~ '[0-9]'))
 then 'address:'||encode(sha256(convert_to(p.category||'|'||d.postal_code||'|'||nucleo.address_key(d),'UTF8')),'hex')
 else 'single:'||l.id::text end
 from nucleo.listings l join nucleo.canonical_properties p on p.id=l.property_id join nucleo.listing_details d on d.listing_id=l.id
 where l.id=p_listing;
$$;
create function nucleo.sync_public_listing_group(p_release uuid)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare r nucleo.release_requests%rowtype; match_key text; group_uuid uuid;
begin
 select * into r from nucleo.release_requests where id=p_release;
 if not found or r.state<>'ready' or not nucleo.release_is_current(r) then return;end if;
 match_key:=nucleo.public_match_key(r.listing_id);
 if match_key is null then return;end if;
 insert into nucleo.public_property_groups(private_match_key) values(match_key)
 on conflict(private_match_key) do update set private_match_key=excluded.private_match_key returning id into group_uuid;
 insert into nucleo.public_listing_group_links(listing_id,group_id,release_id) values(r.listing_id,group_uuid,r.id)
 on conflict(listing_id) do update set group_id=excluded.group_id,release_id=excluded.release_id;
end $$;
create function nucleo.public_group_on_release()
returns trigger language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
begin
 if new.state='ready' then perform nucleo.sync_public_listing_group(new.id);end if;
 return new;
end $$;
create trigger sync_group_on_release after insert or update of state on nucleo.release_requests
for each row execute function nucleo.public_group_on_release();
-- Existing eligible releases are included; no unverified or merely saved draft.
do $$ declare r record;begin
 for r in select id from nucleo.release_requests where state='ready' loop
   perform nucleo.sync_public_listing_group(r.id);
 end loop;
end $$;

-- Only allowlisted public fields. No address, exact coordinates, original image,
-- requester, links to internal IDs, CNPJ, owner/contact data, or free-text description.
-- Local place text has a conservative character allowlist, no inline links.
create view nucleo.public_eligible_offers as
 select distinct on (g.group_id,l.purpose,o.id)
 g.group_id,l.purpose,p.category,d.neighborhood,d.city,d.uf,d.bedrooms,d.parking,d.area_m2,
 l.price_cents,o.id as advertiser_id,o.public_name as advertiser_name,r.created_at as released_at
 from nucleo.public_listing_group_links g
 join nucleo.release_requests r on r.id=g.release_id and r.listing_id=g.listing_id
 join nucleo.listings l on l.id=g.listing_id
 join nucleo.canonical_properties p on p.id=l.property_id
 join nucleo.listing_details d on d.listing_id=l.id
 join nucleo.organizations o on o.id=l.organization_id
 where r.state='ready' and nucleo.release_is_current(r)
 and d.neighborhood ~ '^[[:alpha:][:digit:] .''-]{2,120}$'
 and d.city ~ '^[[:alpha:] .''-]{2,120}$'
 and o.public_name ~ '^[[:alnum:] .''&/(),-]{2,160}$'
 order by g.group_id,l.purpose,o.id,r.created_at desc,r.id;
revoke all on nucleo.public_eligible_offers from public,anon,authenticated;

create function nucleo.public_fold(value text)
returns text language sql immutable set search_path=pg_catalog
as $$ select translate(lower(value),'áàâãäéèêëíìîïóòôõöúùûüç','aaaaaeeeeiiiiooooouuuuc'); $$;

create function public.nucleo_public_catalog(
 p_purpose text default null,p_category text default null,p_location text default null,
 p_min_bedrooms integer default null,p_min_parking integer default null,p_max_price bigint default null,
 p_offset integer default 0,p_limit integer default 24
)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
begin
 if p_purpose is not null and p_purpose not in ('sale','rent') then raise exception 'invalid purpose' using errcode='22023';end if;
 if p_category is not null and p_category not in ('apartment','house','townhouse','land','commercial','rural','other') then raise exception 'invalid category' using errcode='22023';end if;
 if p_limit is null or p_limit not between 1 and 100 or p_offset is null or p_offset<0 or p_offset>10000000 or char_length(coalesce(p_location,''))>200
 or (p_min_bedrooms is not null and p_min_bedrooms not between 0 and 100) or (p_min_parking is not null and p_min_parking not between 0 and 100) or (p_max_price is not null and p_max_price not between 1 and 9007199254740991) then raise exception 'invalid filters' using errcode='22023';end if;
 return (
 with matched as (
 select * from nucleo.public_eligible_offers o
 where (p_purpose is null or o.purpose=p_purpose) and (p_category is null or o.category=p_category)
 and (p_location is null or position(nucleo.public_fold(btrim(p_location)) in nucleo.public_fold(o.neighborhood||', '||o.city||', '||o.uf))>0)
 and (p_min_bedrooms is null or o.bedrooms>=p_min_bedrooms) and (p_min_parking is null or o.parking>=p_min_parking)
 and (p_max_price is null or o.price_cents<=p_max_price)
 ), groups as (
 select group_id as id,purpose,category,min(neighborhood) as neighborhood,min(city) as city,min(uf) as uf,
 case when min(bedrooms)=max(bedrooms) then min(bedrooms) else null end as bedrooms,
 case when min(parking)=max(parking) then min(parking) else null end as parking,
 case when min(area_m2)=max(area_m2) then min(area_m2) else null end as area,
 min(price_cents) as price_cents,count(*) as advertiser_count,max(released_at) as released_at
 from matched group by group_id,purpose,category
 ), page as (select * from groups order by released_at desc,id,purpose offset p_offset limit p_limit)
 select jsonb_build_object('total',(select count(*) from groups),'items',(select coalesce(jsonb_agg(to_jsonb(page) order by released_at desc,id,purpose),'[]'::jsonb) from page))
 );
end $$;

create function public.nucleo_public_property(p_group uuid,p_purpose text)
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
 select to_jsonb(grouped)||jsonb_build_object('offers',(select jsonb_agg(jsonb_build_object('id',advertiser_id,'name',advertiser_name,'price_cents',price_cents) order by price_cents,advertiser_name,advertiser_id) from offers)) from grouped;
$$;
create function public.nucleo_public_regions()
returns jsonb language sql stable security definer set search_path=pg_catalog,nucleo
as $$
 select coalesce(jsonb_agg(to_jsonb(x) order by x.city,x.neighborhood,x.uf),'[]'::jsonb) from
 (select distinct city,neighborhood,uf from nucleo.public_eligible_offers order by city,neighborhood,uf limit 200) x;
$$;
revoke all on function nucleo.public_match_key(uuid),nucleo.sync_public_listing_group(uuid),nucleo.public_group_on_release(),nucleo.public_fold(text) from public,anon,authenticated;
revoke all on function public.nucleo_public_catalog(text,text,text,integer,integer,bigint,integer,integer),public.nucleo_public_property(uuid,text),public.nucleo_public_regions() from public,anon,authenticated;
grant execute on function public.nucleo_public_catalog(text,text,text,integer,integer,bigint,integer,integer),public.nucleo_public_property(uuid,text),public.nucleo_public_regions() to anon,authenticated;
commit;
