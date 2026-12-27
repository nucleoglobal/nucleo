-- Only an approximate position chosen by an authorized professional is stored.
begin;
create table nucleo.listing_map_locations (
 listing_id uuid primary key references nucleo.listing_details(listing_id) on delete cascade,
 latitude numeric(5,2) not null check(latitude between -34 and 6),
 longitude numeric(5,2) not null check(longitude between -74 and -28),
 updated_at timestamptz not null default now()
);
alter table nucleo.listing_map_locations enable row level security;
revoke all on nucleo.listing_map_locations from public,anon,authenticated;
create index listing_map_bounds_idx on nucleo.listing_map_locations(latitude,longitude);
create function nucleo.invalidate_listing_map() returns trigger language plpgsql security definer set search_path=pg_catalog,nucleo
as $$begin
 if (old.street,old.street_number,old.complement,old.neighborhood,old.city,old.uf,old.postal_code)
 is distinct from (new.street,new.street_number,new.complement,new.neighborhood,new.city,new.uf,new.postal_code) then
 delete from nucleo.listing_map_locations where listing_id=new.listing_id;
 end if;
 return new;
end$$;
create trigger invalidate_listing_map after update on nucleo.listing_details for each row execute function nucleo.invalidate_listing_map();
create function public.nucleo_listing_map(p_listing uuid) returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$begin
 if not nucleo.can_read_draft(p_listing) then raise exception 'listing unavailable' using errcode='42501';end if;
 return (select jsonb_build_object('latitude',latitude,'longitude',longitude) from nucleo.listing_map_locations where listing_id=p_listing);
end$$;
create function public.nucleo_save_listing_map(p_listing uuid,p_revision bigint,p_lat numeric,p_lng numeric) returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$declare rev bigint;begin
 if not nucleo.can_edit_draft_content(p_listing) then raise exception 'listing unavailable' using errcode='42501';end if;
 perform 1 from nucleo.listings where id=p_listing for update;
 if not nucleo.can_edit_draft_content(p_listing) then raise exception 'listing unavailable' using errcode='42501';end if;
 select revision into rev from nucleo.listing_details where listing_id=p_listing for update;
 if rev is null or rev is distinct from p_revision then raise exception 'stale intake' using errcode='22023';end if;
 if p_lat is null and p_lng is null then delete from nucleo.listing_map_locations where listing_id=p_listing;return;end if;
 if p_lat is null or p_lng is null or not (p_lat between -34 and 6 and p_lng between -74 and -28) then raise exception 'invalid position' using errcode='22023';end if;
 insert into nucleo.listing_map_locations(listing_id,latitude,longitude) values(p_listing,round(p_lat,2),round(p_lng,2))
 on conflict(listing_id) do update set latitude=excluded.latitude,longitude=excluded.longitude,updated_at=now();
end$$;

-- Same structured criteria and offer-ranking logic as the public search.
-- Filter the stored approximate coordinates, never the private address.
create function public.nucleo_map_search(p_purpose text,p_categories text[],p_locations text[],p_beds integer,p_parking integer,p_suites integer,p_area integer,p_price bigint,p_amenities text[],p_empty boolean,p_south numeric,p_west numeric,p_north numeric,p_east numeric)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$begin
 if p_purpose is null or p_purpose not in ('sale','rent','all') or cardinality(p_categories)>7 or cardinality(p_locations)>10 or cardinality(p_amenities)>11
 or p_beds not between 0 and 100 or p_parking not between 0 and 100 or p_suites not between 0 and 100 or p_area not between 1 and 1000000 or p_price not between 1 and 9007199254740991
 or exists(select 1 from unnest(p_locations) as loc(value) where char_length(loc.value)>100 or char_length(btrim(loc.value))<1)
 or p_south is null or p_north is null or p_west is null or p_east is null
 or not (p_south>=-90 and p_north<=90 and p_west>=-180 and p_east<=180 and p_south<p_north and p_west<p_east and p_north-p_south<=15 and p_east-p_west<=15)
 then raise exception 'invalid map search' using errcode='22023';end if;
 return (with matched as (
 select e.*,m.latitude,m.longitude,
 array(select distinct amenity from unnest(nucleo.search_amenities(coalesce(e.description,'')||' '||coalesce(e.features,''),p_amenities)||nucleo.search_amenities(array_to_string(e.condo_amenities,', '),p_amenities)||nucleo.search_amenities(e.condo_other,p_amenities)) as listed(amenity) order by amenity) as mentions
 from nucleo.listing_map_locations m join nucleo.public_eligible_offers e on e.listing_id=m.listing_id
 where not coalesce(p_empty,false)
 and m.latitude between p_south and p_north and m.longitude between p_west and p_east
 and (p_purpose='all' or e.purpose=p_purpose)
 and (coalesce(cardinality(p_categories),0)=0 or e.category=any(p_categories))
 and (coalesce(cardinality(p_locations),0)=0 or exists(select 1 from unnest(p_locations) as loc(value) where position(nucleo.public_fold(btrim(loc.value)) in nucleo.public_fold(coalesce(e.neighborhood,'')||', '||coalesce(e.city,'')||', '||coalesce(e.uf,'')))>0))
 and (p_beds is null or e.bedrooms>=p_beds) and (p_parking is null or e.parking>=p_parking) and (p_suites is null or e.suites>=p_suites)
 and (p_area is null or e.area_m2>=p_area) and (p_price is null or e.price_cents<=p_price)
 ), ranked as (
 select m.*,count(*) over(partition by group_id,purpose) as advertiser_count,row_number() over(partition by group_id,purpose order by cardinality(mentions) desc,price_cents,advertiser_id) as pick from matched m
 ), selected as (select * from ranked where pick=1), page_rows as (
 select r.group_id as id,r.purpose,r.category,r.neighborhood,r.city,r.uf,r.bedrooms,r.parking,r.area_m2 as area,r.suites,r.price_cents,r.advertiser_count,r.advertiser_id as matched_offer_id,r.released_at,r.title,r.mentions,r.latitude,r.longitude,
 (select a.photo_id from nucleo.public_photo_assets a where a.listing_id=r.listing_id order by a.photo_rank,a.photo_id limit 1) as cover_photo
 from selected r order by cardinality(r.mentions) desc,r.released_at desc,r.group_id,r.purpose limit 500
 )
 select jsonb_build_object('total',(select count(*) from selected),'items',(select coalesce(jsonb_agg(to_jsonb(p) order by p.id,p.purpose),'[]'::jsonb) from page_rows p)));
end$$;
revoke all on function nucleo.invalidate_listing_map(),public.nucleo_listing_map(uuid),public.nucleo_save_listing_map(uuid,bigint,numeric,numeric),public.nucleo_map_search(text,text[],text[],integer,integer,integer,integer,bigint,text[],boolean,numeric,numeric,numeric,numeric) from public,anon,authenticated;
grant execute on function public.nucleo_listing_map(uuid),public.nucleo_save_listing_map(uuid,bigint,numeric,numeric) to authenticated;
grant execute on function public.nucleo_map_search(text,text[],text[],integer,integer,integer,integer,bigint,text[],boolean,numeric,numeric,numeric,numeric) to anon,authenticated;
commit;
