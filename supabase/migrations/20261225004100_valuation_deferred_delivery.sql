begin;
-- Public intake returns receipt only. The computed report stays available to authorized Control and professional workflows.
create or replace function public.nucleo_valuation_create(p_org uuid,p_category text,p_purpose text,p_city text,p_uf text,p_neighborhood text,p_area numeric,p_beds integer,p_parking integer,p_suites integer,p_accept_contact boolean,p_phone text)
returns jsonb language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare rid uuid; report jsonb; criteria jsonb;
begin
 if not nucleo.valuation_actor(p_org) then raise exception 'valuation unavailable' using errcode='42501';end if;
 if (p_org is null and (p_accept_contact is distinct from true or p_phone is null or length(regexp_replace(p_phone,'[^0-9]','','g')) not between 10 and 15)) or (p_org is not null and (p_accept_contact is distinct from false or p_phone is not null))
 or (p_phone is not null and p_phone !~ '^[0-9+ ()-]{8,24}$') then raise exception 'invalid contact request' using errcode='22023';end if;
 if p_category is null or p_category not in ('apartment','house','townhouse','land','commercial','rural','other') or p_purpose is null or p_purpose not in ('sale','rent')
 or p_city is null or char_length(btrim(p_city)) not between 2 and 100 or p_uf is null or p_uf !~ '^[A-Z]{2}$'
 or p_neighborhood is null or char_length(btrim(p_neighborhood)) not between 2 and 100
 or p_area is null or p_area not between 5 and 1000000 or scale(p_area)>2
 or (p_beds is not null and p_beds not between 0 and 100) or (p_parking is not null and p_parking not between 0 and 100)
 or (p_suites is not null and p_suites not between 0 and 100) or (p_beds is not null and p_suites>p_beds)
 then raise exception 'invalid valuation criteria' using errcode='22023';end if;
 perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text,38));
 if (select count(*) from nucleo.property_valuations v where v.actor_id=auth.uid() and v.created_at>now()-interval '1 hour')>=10 then
 raise exception 'valuation request frequency' using errcode='54000';end if;
 criteria:=jsonb_build_object('category',p_category,'purpose',p_purpose,'city',btrim(p_city),'uf',p_uf,'neighborhood',btrim(p_neighborhood),'area',p_area,'bedrooms',p_beds,'parking',p_parking,'suites',p_suites);
 with eligible as (
 select e.group_id,e.purpose,e.area_m2,e.price_cents,e.neighborhood,e.bedrooms,e.parking,e.suites,
 abs(e.area_m2-p_area)/p_area as distance,
 e.price_cents::numeric/e.area_m2 as sqm
 from nucleo.public_eligible_offers e
 where e.category=p_category and e.purpose=p_purpose and e.uf=p_uf
 and nucleo.public_fold(btrim(e.city))=nucleo.public_fold(btrim(p_city))
 and nucleo.public_fold(btrim(e.neighborhood))=nucleo.public_fold(btrim(p_neighborhood))
 and e.area_m2 between p_area*0.7 and p_area*1.3 and e.area_m2>0 and e.price_cents>0
 and (p_beds is null or (e.bedrooms is not null and abs(e.bedrooms-p_beds)<=1))
 and (p_parking is null or (e.parking is not null and abs(e.parking-p_parking)<=1))
 and (p_suites is null or (e.suites is not null and abs(e.suites-p_suites)<=1))
 ), unique_offers as (
 select distinct on(group_id) * from eligible order by group_id,price_cents,area_m2,bedrooms,parking,suites
 ), sample as (
 select * from unique_offers order by distance,group_id limit 60
 ), stats as (
 select count(*) n,percentile_cont(0.25) within group(order by sqm) q1,percentile_cont(0.5) within group(order by sqm) med,percentile_cont(0.75) within group(order by sqm) q3 from sample
 )
 select jsonb_build_object('method','public-asking-price-v1','sample_count',n,'status',case when n>=5 then 'estimated' else 'insufficient' end,
 'low_cents',case when n>=5 then round(q1::numeric*p_area) end,'mid_cents',case when n>=5 then round(med::numeric*p_area) end,'high_cents',case when n>=5 then round(q3::numeric*p_area) end,'sqm_cents',case when n>=5 then round(med::numeric) end,
 'comparables',(select coalesce(jsonb_agg(jsonb_build_object('id',s.group_id,'area',s.area_m2,'price_cents',s.price_cents,'bedrooms',s.bedrooms,'parking',s.parking,'suites',s.suites) order by s.distance,s.group_id),'[]'::jsonb) from sample s))
 into report from stats;
 insert into nucleo.property_valuations(actor_id,organization_id,criteria,report) values(auth.uid(),p_org,criteria,report) returning id into rid;
 if p_org is null then
 insert into nucleo.valuation_contact_consents(valuation_id,recipient,phone,policy_version) values(rid,'nucleo',p_phone,'valuation-contact-v2');
 end if;
 return jsonb_build_object('id',rid,'criteria',criteria,'report',case when p_org is null then null else report end,'created_at',now(),'consent',case when p_org is null then jsonb_build_object('recipient','nucleo','granted_at',now(),'revoked_at',null) else null end);
end $$;

create or replace function public.nucleo_valuation_history(p_org uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.valuation_actor(p_org) then raise exception 'valuation unavailable' using errcode='42501';end if;
 return (select coalesce(jsonb_agg(to_jsonb(x) order by x.created_at desc),'[]'::jsonb) from (
 select v.id,v.criteria,case when p_org is null then null else v.report end as report,v.created_at,case when c.valuation_id is null then null else jsonb_build_object('recipient',c.recipient,'agency_id',c.agency_id,'granted_at',c.granted_at,'revoked_at',c.revoked_at) end consent,
 (select coalesce(jsonb_agg(split_part(o.name,'/',2) order by o.name),'[]'::jsonb) from storage.objects o where o.bucket_id='nucleo-valuation-photos' and o.name ~ ('^'||v.id::text||'/(0[1-9]|1[0-9]|2[0-5])$')) photos
 from nucleo.property_valuations v left join nucleo.valuation_contact_consents c on c.valuation_id=v.id
 where v.actor_id=auth.uid() and v.organization_id is not distinct from p_org order by v.created_at desc,v.id limit 30
 ) x);
end $$;

commit;
