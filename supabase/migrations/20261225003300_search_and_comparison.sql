begin;
-- Only eligible offers; all fields and the cover are drawn from the same offer.
create function nucleo.search_amenities(p_text text,p_requested text[])
returns text[] language sql stable set search_path=pg_catalog,nucleo
as $$
 select coalesce(array_agg(v.key order by v.key),'{}'::text[]) from (values
 ('pool','piscina'),('balcony','sacada'),('barbecue','churrasqueira'),('gym','academia'),('elevator','elevador'),('furnished','mobiliado'),('garden','jardim'),('doorman','portaria'),('playground','playground'),('office','escritorio'),('suite','suite')) v(key,term)
 where v.key=any(coalesce(p_requested,'{}'::text[]))
 and nucleo.public_fold(coalesce(p_text,'')) ~ ('(^|[^a-z0-9])'||v.term||'s?([^a-z0-9]|$)')
 and nucleo.public_fold(coalesce(p_text,'')) !~ ('(^|[^a-z0-9])(sem|nao possui|nao tem) +[^.,;]{0,30}'||v.term||'s?([^a-z0-9]|$)');
$$;
create function nucleo.search_catalog_scoped(p_org uuid,p_purpose text,p_categories text[],p_locations text[],p_beds integer,p_parking integer,p_suites integer,p_area integer,p_price bigint,p_amenities text[],p_empty boolean,p_page integer)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$ begin
 if p_purpose not in ('sale','rent','all') or cardinality(p_categories)>7 or cardinality(p_locations)>10 or cardinality(p_amenities)>11
 or p_page is null or p_page not between 1 and 416667 or p_beds not between 0 and 100 or p_parking not between 0 and 100 or p_suites not between 0 and 100
 or p_area not between 1 and 1000000 or p_price not between 1 and 9007199254740991
 or exists(select 1 from unnest(p_locations) as loc(value) where char_length(loc.value)>100 or char_length(btrim(loc.value))<1) then raise exception 'invalid search' using errcode='22023';end if;
 return (with matched as (
 select e.*,nucleo.search_amenities(coalesce(e.description,'')||' '||coalesce(e.features,''),p_amenities) as mentions
 from nucleo.public_eligible_offers e
 where not coalesce(p_empty,false) and (p_org is null or e.advertiser_id=p_org)
 and (p_purpose is null or p_purpose='all' or e.purpose=p_purpose)
 and (coalesce(cardinality(p_categories),0)=0 or e.category=any(p_categories))
 and (coalesce(cardinality(p_locations),0)=0 or exists(select 1 from unnest(p_locations) as loc(value) where position(nucleo.public_fold(btrim(loc.value)) in nucleo.public_fold(coalesce(e.neighborhood,'')||', '||coalesce(e.city,'')||', '||coalesce(e.uf,'')))>0))
 and (p_beds is null or e.bedrooms>=p_beds) and (p_parking is null or e.parking>=p_parking) and (p_suites is null or e.suites>=p_suites)
 and (p_area is null or e.area_m2>=p_area) and (p_price is null or e.price_cents<=p_price)
 ), ranked as (
 select m.*,count(*) over(partition by group_id,purpose) as advertiser_count,row_number() over(partition by group_id,purpose order by cardinality(mentions) desc,price_cents,advertiser_id) as pick
 from matched m
 ), selected as (select * from ranked where pick=1), page_rows as (
 select r.group_id as id,r.purpose,r.category,r.neighborhood,r.city,r.uf,r.bedrooms,r.parking,r.area_m2 as area,r.area_m2,r.suites,
 r.price_cents,r.advertiser_count,r.advertiser_id as matched_offer_id,r.released_at,r.title,r.description,r.mentions,
 (select a.photo_id from nucleo.public_photo_assets a where a.listing_id=r.listing_id order by a.photo_rank,a.photo_id limit 1) as cover_photo
 from selected r order by cardinality(r.mentions) desc,r.released_at desc,r.group_id,r.purpose limit 24 offset (p_page-1)*24
 )
 select jsonb_build_object('total',(select count(*) from selected),'items',(select coalesce(jsonb_agg(to_jsonb(p)||jsonb_build_object('photo_id',p.cover_photo) order by cardinality(p.mentions) desc,p.released_at desc,p.id,p.purpose),'[]'::jsonb) from page_rows p)));
end $$;
create function public.nucleo_search_public(p_slug text,p_purpose text,p_categories text[],p_locations text[],p_beds integer,p_parking integer,p_suites integer,p_area integer,p_price bigint,p_amenities text[],p_empty boolean,p_page integer)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$ declare org uuid;begin
 if p_slug is not null then
 select s.organization_id into org from nucleo.agency_sites s where s.published_slug=p_slug and nucleo.site_is_live(s.organization_id);
 if org is null then return null;end if;
 end if;
 return nucleo.search_catalog_scoped(org,p_purpose,p_categories,p_locations,p_beds,p_parking,p_suites,p_area,p_price,p_amenities,p_empty,p_page);
end $$;
create function public.nucleo_search_preview(p_org uuid,p_purpose text,p_categories text[],p_locations text[],p_beds integer,p_parking integer,p_suites integer,p_area integer,p_price bigint,p_amenities text[],p_empty boolean,p_page integer)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.site_manage(p_org) then raise exception 'preview denied' using errcode='42501';end if;
 return nucleo.search_catalog_scoped(p_org,p_purpose,p_categories,p_locations,p_beds,p_parking,p_suites,p_area,p_price,p_amenities,p_empty,p_page);
end $$;

-- Favorites resolve fresh public facts; no stored price or private inventory.
create function public.nucleo_compare_public(p_slug text,p_refs jsonb)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$ declare org uuid;begin
 if jsonb_typeof(p_refs) is distinct from 'array' then raise exception 'invalid selection' using errcode='22023';end if;
 if jsonb_array_length(p_refs)>24 then raise exception 'request batch too large' using errcode='22023';end if;
 if p_slug is not null then
 select s.organization_id into org from nucleo.agency_sites s where s.published_slug=p_slug and nucleo.site_is_live(s.organization_id);
 if org is null then return '[]'::jsonb;end if;
 end if;
 return (with refs as (
 select distinct x.value->>'id' as id,x.value->>'purpose' as purpose from jsonb_array_elements(p_refs) as x(value)
 where x.value->>'id' ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' and x.value->>'purpose' in ('sale','rent')
 ), picked as (
 select distinct on(e.group_id,e.purpose) e.* from nucleo.public_eligible_offers e join refs r on r.id=e.group_id::text and r.purpose=e.purpose
 where org is null or e.advertiser_id=org
 order by e.group_id,e.purpose,e.price_cents,e.advertiser_id
 )
 select coalesce(jsonb_agg(jsonb_build_object('id',e.group_id,'purpose',e.purpose,'category',e.category,'title',e.title,'neighborhood',e.neighborhood,'city',e.city,'uf',e.uf,'price_cents',e.price_cents,'bedrooms',e.bedrooms,'parking',e.parking,'suites',e.suites,'area',e.area_m2,'condo_cents',e.condo_cents,'iptu_annual_cents',e.iptu_annual_cents,'advertiser_id',e.advertiser_id,'advertiser_name',e.advertiser_name,
 'mentions',nucleo.search_amenities(coalesce(e.description,'')||' '||coalesce(e.features,''),array['pool','balcony','barbecue','gym','elevator','furnished','garden','doorman','playground','office','suite']),
 'photo_id',(select a.photo_id from nucleo.public_photo_assets a where a.listing_id=e.listing_id order by a.photo_rank,a.photo_id limit 1)) order by e.group_id,e.purpose),'[]'::jsonb) from picked e);
end $$;
revoke all on function nucleo.search_amenities(text,text[]),nucleo.search_catalog_scoped(uuid,text,text[],text[],integer,integer,integer,integer,bigint,text[],boolean,integer),public.nucleo_search_public(text,text,text[],text[],integer,integer,integer,integer,bigint,text[],boolean,integer),public.nucleo_search_preview(uuid,text,text[],text[],integer,integer,integer,integer,bigint,text[],boolean,integer),public.nucleo_compare_public(text,jsonb) from public,anon,authenticated;
grant execute on function public.nucleo_search_public(text,text,text[],text[],integer,integer,integer,integer,bigint,text[],boolean,integer),public.nucleo_compare_public(text,jsonb) to anon,authenticated;
grant execute on function public.nucleo_search_preview(uuid,text,text[],text[],integer,integer,integer,integer,bigint,text[],boolean,integer) to authenticated;
commit;
