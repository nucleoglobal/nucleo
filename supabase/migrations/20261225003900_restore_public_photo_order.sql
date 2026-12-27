begin;
-- Preserve the user-selected gallery order after the condominium projections (036/037).
-- Forward-only repair: retain all public fields and privileges; no data rewrite.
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
 'title',title,'description',description,'features',features,'condo_amenities',condo_amenities,'condo_other',condo_other,'bedrooms',bedrooms,'parking',parking,'area',area_m2,'suites',suites,'bathrooms',bathrooms,'total_area_m2',total_area_m2,
 'condo_cents',condo_cents,'iptu_annual_cents',iptu_annual_cents,'furnishing',furnishing,'condition',condition,'occupancy',occupancy,
 'photos',(select coalesce(jsonb_agg(a.photo_id order by a.photo_rank,a.slot,a.photo_id),'[]'::jsonb) from nucleo.public_photo_assets a where a.listing_id=offers.listing_id))
 order by advertiser_name,advertiser_id) from offers)) from grouped;
$$;

commit;
