begin;
-- Shared geocoding index. A full address is sent only for a currently published offer.
-- Complements are intentionally excluded (one building can have many units).
create function nucleo.map_address_key(p_street text,p_number text,p_neighborhood text,p_city text,p_uf text,p_zip text)
returns text language sql immutable set search_path=pg_catalog
as $$select md5(jsonb_build_array(lower(btrim(coalesce(p_street,''))),lower(btrim(coalesce(p_number,''))),lower(btrim(coalesce(p_neighborhood,''))),lower(btrim(coalesce(p_city,''))),upper(btrim(coalesce(p_uf,''))),regexp_replace(coalesce(p_zip,''),'[^0-9]','','g'))::text)$$;

create table nucleo.map_geocodes (
 address_key text primary key check(address_key ~ '^[0-9a-f]{32}$'),
 position point,
 approximate boolean,
 provider text check(provider='maptiler'),
 state text not null default 'pending' check(state in ('pending','leased','resolved','retry','not_found')),
 lease_token uuid,
 lease_until timestamptz,
 next_attempt timestamptz not null default now(),
 attempts integer not null default 0,
 updated_at timestamptz not null default now(),
 check ((state='resolved') = (position is not null and approximate is not null and provider is not null)),
 check (position is null or (position[0] between -74 and -28 and position[1] between -34 and 6))
);
alter table nucleo.map_geocodes enable row level security;
revoke all on nucleo.map_geocodes from public,anon,authenticated,service_role;
create index map_geocodes_spatial_idx on nucleo.map_geocodes using gist(position) where state='resolved';
create index map_geocodes_pending_idx on nucleo.map_geocodes(next_attempt) where state<>'resolved';
create index listing_details_map_address_idx on nucleo.listing_details(nucleo.map_address_key(street,street_number,neighborhood,city,uf,postal_code));
comment on table nucleo.map_geocodes is 'Stored geocoding results from MapTiler Geocoding API; © MapTiler © OpenStreetMap contributors. No map tiles stored.';
create table nucleo.map_geocode_budget(day date primary key, reserved integer not null default 0 check(reserved>=0));
alter table nucleo.map_geocode_budget enable row level security;
revoke all on nucleo.map_geocode_budget from public,anon,authenticated,service_role;

-- Discover only published addresses; the worker alone is permitted to lease and finish jobs.
create function public.nucleo_map_geocode_claim(p_limit integer,p_daily_limit integer)
returns jsonb language plpgsql security definer set search_path=pg_catalog,nucleo
as $$declare v_day date:=(now() at time zone 'UTC')::date; v_remaining integer; v_jobs jsonb; v_limit integer;begin
 if p_limit is null or p_limit not between 1 and 50 or p_daily_limit is null or p_daily_limit not between 1 and 10000 then raise exception 'invalid geocode budget' using errcode='22023';end if;
 insert into nucleo.map_geocode_budget(day) values(v_day) on conflict do nothing;
 select greatest(p_daily_limit-reserved,0) into v_remaining from nucleo.map_geocode_budget where day=v_day for update;
 v_limit:=least(p_limit,v_remaining);
 if v_limit=0 then return '[]'::jsonb;end if;
 insert into nucleo.map_geocodes(address_key)
 select distinct nucleo.map_address_key(d.street,d.street_number,d.neighborhood,d.city,d.uf,d.postal_code)
 from nucleo.public_eligible_offers e join nucleo.listing_details d on d.listing_id=e.listing_id
 where not exists(select 1 from nucleo.map_geocodes g where g.address_key=nucleo.map_address_key(d.street,d.street_number,d.neighborhood,d.city,d.uf,d.postal_code))
 limit v_limit
 on conflict do nothing;
 with eligible as materialized (
 select distinct on (g.address_key) g.address_key,d.street,d.street_number,d.neighborhood,d.city,d.uf,d.postal_code
 from nucleo.map_geocodes g join nucleo.listing_details d on g.address_key=nucleo.map_address_key(d.street,d.street_number,d.neighborhood,d.city,d.uf,d.postal_code)
 join nucleo.public_eligible_offers e on e.listing_id=d.listing_id
 where g.state<>'resolved' and g.next_attempt<=now() and (g.state<>'leased' or g.lease_until<=now())
 order by g.address_key,d.listing_id
 ), picked as (
 select g.address_key from nucleo.map_geocodes g join eligible e on e.address_key=g.address_key
 order by g.next_attempt,g.address_key limit v_limit for update of g skip locked
 ), leased as (
 update nucleo.map_geocodes g set state='leased',lease_token=gen_random_uuid(),lease_until=now()+interval '30 minutes',attempts=attempts+1,updated_at=now()
 from picked where g.address_key=picked.address_key returning g.address_key,g.lease_token
 )
 select coalesce(jsonb_agg(to_jsonb(e)||jsonb_build_object('lease_token',l.lease_token)),'[]'::jsonb) into v_jobs
 from leased l join eligible e on e.address_key=l.address_key;
 update nucleo.map_geocode_budget set reserved=reserved+jsonb_array_length(v_jobs) where day=v_day;
 return v_jobs;
end$$;

create function public.nucleo_map_geocode_finish(p_address_key text,p_lease_token uuid,p_status text,p_lat double precision,p_lng double precision,p_approximate boolean)
returns boolean language plpgsql security definer set search_path=pg_catalog,nucleo
as $$begin
 if p_status is null or p_status not in ('resolved','retry','not_found') then raise exception 'invalid geocode outcome' using errcode='22023';end if;
 if p_status='resolved' and (p_lat is null or p_lng is null or p_approximate is null or not (p_lat between -34 and 6 and p_lng between -74 and -28)) then raise exception 'invalid coordinates' using errcode='22023';end if;
 update nucleo.map_geocodes set state=p_status,
 position=case when p_status='resolved' then point(p_lng,p_lat) else null end,
 approximate=case when p_status='resolved' then p_approximate else null end,
 provider=case when p_status='resolved' then 'maptiler' else null end,
 lease_token=null,lease_until=null,updated_at=now(),
 next_attempt=case when p_status='not_found' then now()+interval '30 days' when p_status='retry' then now()+interval '1 day' else now() end
 where address_key=p_address_key and state='leased' and lease_token=p_lease_token and lease_until>now();
 return found;
end$$;

-- One bounded response per viewport: at most 144 aggregate cells and 24 cards per page.
create function public.nucleo_map_viewport(p_purpose text,p_categories text[],p_locations text[],p_beds integer,p_parking integer,p_suites integer,p_area integer,p_price bigint,p_amenities text[],p_empty boolean,p_south numeric,p_west numeric,p_north numeric,p_east numeric,p_page integer)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$begin
 if p_purpose is null or p_purpose not in ('sale','rent','all') or cardinality(p_categories)>7 or cardinality(p_locations)>10 or cardinality(p_amenities)>11
 or p_beds not between 0 and 100 or p_parking not between 0 and 100 or p_suites not between 0 and 100 or p_area not between 1 and 1000000 or p_price not between 1 and 9007199254740991
 or exists(select 1 from unnest(p_locations) as loc(value) where char_length(loc.value)>100 or char_length(btrim(loc.value))<1)
 or p_page is null or p_page not between 1 and 1000000 or p_south is null or p_north is null or p_west is null or p_east is null
 or not (p_south>=-90 and p_north<=90 and p_west>=-180 and p_east<=180 and p_south<p_north and p_west<p_east)
 then raise exception 'invalid map viewport' using errcode='22023';end if;
 return (with matched as materialized (
 select e.group_id,e.listing_id,e.purpose,e.category,e.neighborhood,e.city,e.uf,e.bedrooms,e.parking,e.area_m2,e.suites,e.price_cents,e.advertiser_id,e.released_at,e.title,g.position[1] as latitude,g.position[0] as longitude,g.approximate,
 jsonb_build_object('street',d.street,'street_number',d.street_number,'postal_code',d.postal_code,'neighborhood',d.neighborhood,'city',d.city,'uf',d.uf) as address,
 case when coalesce(cardinality(p_amenities),0)=0 then array[]::text[] else array(select distinct amenity from unnest(nucleo.search_amenities(coalesce(e.description,'')||' '||coalesce(e.features,''),p_amenities)||nucleo.search_amenities(array_to_string(e.condo_amenities,', '),p_amenities)||nucleo.search_amenities(e.condo_other,p_amenities)) as listed(amenity) order by amenity) end as mentions
 from nucleo.map_geocodes g
 join nucleo.listing_details d on g.address_key=nucleo.map_address_key(d.street,d.street_number,d.neighborhood,d.city,d.uf,d.postal_code)
 join nucleo.public_eligible_offers e on e.listing_id=d.listing_id
 where g.state='resolved' and g.position <@ box(point(p_west::float8,p_south::float8),point(p_east::float8,p_north::float8))
 and not coalesce(p_empty,false) and (p_purpose='all' or e.purpose=p_purpose)
 and (coalesce(cardinality(p_categories),0)=0 or e.category=any(p_categories))
 and (coalesce(cardinality(p_locations),0)=0 or exists(select 1 from unnest(p_locations) as loc(value) where position(nucleo.public_fold(btrim(loc.value)) in nucleo.public_fold(coalesce(e.neighborhood,'')||', '||coalesce(e.city,'')||', '||coalesce(e.uf,'')))>0))
 and (p_beds is null or e.bedrooms>=p_beds) and (p_parking is null or e.parking>=p_parking) and (p_suites is null or e.suites>=p_suites)
 and (p_area is null or e.area_m2>=p_area) and (p_price is null or e.price_cents<=p_price)
 ), ranked as (
 select m.*,count(*) over(partition by group_id,purpose) as advertiser_count,row_number() over(partition by group_id,purpose order by cardinality(mentions) desc,price_cents,advertiser_id) as pick from matched m
 ), selected as materialized (select * from ranked where pick=1),
 cells as (
 select least(11,greatest(0,floor((latitude-p_south::float8)/(p_north-p_south)::float8*12)::int)) as cy,
 least(11,greatest(0,floor((longitude-p_west::float8)/(p_east-p_west)::float8*12)::int)) as cx,
 count(*) as count,avg(latitude) as latitude,avg(longitude) as longitude,min(latitude) as south,max(latitude) as north,min(longitude) as west,max(longitude) as east,bool_or(approximate) as approximate,
 min(price_cents) as price_cents,case when count(*)=1 then min(group_id::text) end as id,case when count(*)=1 then min(purpose::text) end as purpose,case when count(*)=1 then min(advertiser_id::text) end as matched_offer_id
 from selected group by 1,2
 ), page_rows as (
 select r.group_id as id,r.purpose,r.category,r.neighborhood,r.city,r.uf,r.bedrooms,r.parking,r.area_m2 as area,r.suites,r.price_cents,r.advertiser_count,r.advertiser_id as matched_offer_id,r.released_at,r.title,r.mentions,r.latitude,r.longitude,r.approximate,r.address,
 (select a.photo_id from nucleo.public_photo_assets a where a.listing_id=r.listing_id order by a.photo_rank,a.photo_id limit 1) as cover_photo
 from selected r order by cardinality(r.mentions) desc,r.released_at desc,r.group_id,r.purpose limit 24 offset ((p_page::bigint-1)*24)
 )
 select jsonb_build_object('total',(select count(*) from selected),'items',(select coalesce(jsonb_agg(to_jsonb(p)),'[]'::jsonb) from page_rows p),'clusters',(select coalesce(jsonb_agg(to_jsonb(c)),'[]'::jsonb) from cells c)));
end$$;
revoke all on function nucleo.map_address_key(text,text,text,text,text,text),public.nucleo_map_geocode_claim(integer,integer),public.nucleo_map_geocode_finish(text,uuid,text,double precision,double precision,boolean),public.nucleo_map_viewport(text,text[],text[],integer,integer,integer,integer,bigint,text[],boolean,numeric,numeric,numeric,numeric,integer) from public,anon,authenticated,service_role;
grant execute on function public.nucleo_map_geocode_claim(integer,integer),public.nucleo_map_geocode_finish(text,uuid,text,double precision,double precision,boolean) to service_role;
grant execute on function public.nucleo_map_viewport(text,text[],text[],integer,integer,integer,integer,bigint,text[],boolean,numeric,numeric,numeric,numeric,integer) to anon,authenticated;
commit;
