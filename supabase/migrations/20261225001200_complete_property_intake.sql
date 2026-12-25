-- Expand the private ficha without changing existing offers or public projections.
begin;
alter table nucleo.listing_details
 add column total_area_m2 numeric(12,2) check(total_area_m2>0 and total_area_m2<=1000000000),
 add column building_name text check(char_length(building_name)<=160),
 add column floor integer check(floor between -20 and 300),
 add column furnishing text check(furnishing in ('none','partial','full')),
 add column condition text check(condition in ('new','good','renovation','under_construction')),
 add column occupancy text check(occupancy in ('vacant','occupied','rented'));
create or replace function public.nucleo_save_listing_intake(p_listing uuid,p_revision bigint,p_details jsonb)
returns bigint language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare d nucleo.listing_details%rowtype; current_revision bigint;
begin
 if not nucleo.can_edit_draft_content(p_listing) then raise exception 'draft unavailable' using errcode='42501';end if;
 perform 1 from nucleo.listings where id=p_listing for update;
 if not nucleo.can_edit_draft_content(p_listing) then raise exception 'draft unavailable' using errcode='42501';end if;
 select revision into current_revision from nucleo.listing_details where listing_id=p_listing;
 if p_revision is distinct from coalesce(current_revision,0) then raise exception 'stale intake' using errcode='22023';end if;
 if p_details is null or jsonb_typeof(p_details)<>'object' or octet_length(p_details::text)>50000 then raise exception 'invalid intake' using errcode='22023';end if;
 d:=jsonb_populate_record(null::nucleo.listing_details,p_details);
 insert into nucleo.listing_details(listing_id,revision,street,street_number,complement,neighborhood,city,uf,postal_code,area_m2,bedrooms,suites,bathrooms,parking,condo_cents,iptu_annual_cents,description,features,total_area_m2,building_name,floor,furnishing,condition,occupancy)
 values(p_listing,coalesce(current_revision,0)+1,btrim(d.street),btrim(d.street_number),coalesce(btrim(d.complement),''),btrim(d.neighborhood),btrim(d.city),upper(btrim(d.uf)),d.postal_code,d.area_m2,d.bedrooms,d.suites,d.bathrooms,d.parking,d.condo_cents,d.iptu_annual_cents,coalesce(d.description,''),coalesce(d.features,''),d.total_area_m2,d.building_name,d.floor,d.furnishing,d.condition,d.occupancy)
 on conflict(listing_id) do update set revision=excluded.revision,street=excluded.street,street_number=excluded.street_number,complement=excluded.complement,neighborhood=excluded.neighborhood,city=excluded.city,uf=excluded.uf,postal_code=excluded.postal_code,area_m2=excluded.area_m2,bedrooms=excluded.bedrooms,suites=excluded.suites,bathrooms=excluded.bathrooms,parking=excluded.parking,condo_cents=excluded.condo_cents,iptu_annual_cents=excluded.iptu_annual_cents,description=excluded.description,features=excluded.features,total_area_m2=excluded.total_area_m2,building_name=excluded.building_name,floor=excluded.floor,furnishing=excluded.furnishing,condition=excluded.condition,occupancy=excluded.occupancy,updated_at=now();
 return coalesce(current_revision,0)+1;
end $$;

-- One transaction: if any property detail is invalid or unauthorized,
-- the draft and provisional property are rolled back together.
create function public.nucleo_create_complete_intake(p_org uuid,p_category text,p_purpose text,p_title text,p_price_cents bigint,p_details jsonb)
returns uuid language plpgsql security invoker set search_path=pg_catalog,nucleo
as $$
declare listing uuid;
begin
 listing:=public.nucleo_panel_create_draft(p_org,p_category,p_purpose,p_title,p_price_cents);
 if p_details is not null then
  perform public.nucleo_save_listing_intake(listing,0,p_details);
 end if;
 return listing;
end $$;
revoke all on function public.nucleo_create_complete_intake(uuid,text,text,text,bigint,jsonb) from public,anon,authenticated;
grant execute on function public.nucleo_create_complete_intake(uuid,text,text,text,bigint,jsonb) to authenticated;
commit;
