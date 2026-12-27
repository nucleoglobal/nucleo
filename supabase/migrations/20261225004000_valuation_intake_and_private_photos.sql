begin;
-- Preserve existing reports; enforce telephone for all new portal requests.
alter table nucleo.valuation_contact_consents drop constraint valuation_contact_consents_policy_version_check;
alter table nucleo.valuation_contact_consents add constraint valuation_contact_consents_policy_version_check check(policy_version in ('valuation-contact-v1','valuation-contact-v2'));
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
 return jsonb_build_object('id',rid,'criteria',criteria,'report',report,'created_at',now(),'consent',case when p_org is null then jsonb_build_object('recipient','nucleo','granted_at',now(),'revoked_at',null) else null end);
end $$;

create function public.nucleo_valuation_create_v2(p_org uuid,p_category text,p_purpose text,p_city text,p_uf text,p_neighborhood text,p_area numeric,p_beds integer,p_parking integer,p_suites integer,p_accept_contact boolean,p_phone text,p_details jsonb)
returns jsonb language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ declare result jsonb; detail jsonb; begin
 if not nucleo.valuation_actor(p_org) then raise exception 'valuation unavailable' using errcode='42501';end if;
 if p_details is null or jsonb_typeof(p_details)<>'object' or octet_length(p_details::text)>12000
 or exists(select 1 from jsonb_each(p_details) as x(key,value)
 where x.key not in ('postal_code','street','street_number','complement','building_name','total_area','bathrooms','floor','year','condition','furnishing','condo','condo_fee','iptu','features','condo_features','notes','expected_price')
 or jsonb_typeof(x.value)<>'string' or char_length(x.value#>>'{}')>case when x.key in ('features','condo_features','notes') then 1500 else 160 end)
 then raise exception 'invalid valuation details' using errcode='22023';end if;
 detail:=jsonb_strip_nulls(p_details);
 result:=public.nucleo_valuation_create(p_org,p_category,p_purpose,p_city,p_uf,p_neighborhood,p_area,p_beds,p_parking,p_suites,p_accept_contact,p_phone);
 update nucleo.property_valuations v set criteria=v.criteria||jsonb_build_object('details',detail) where v.id=(result->>'id')::uuid and v.actor_id=auth.uid();
 return jsonb_set(result,'{criteria,details}',detail,true);
end $$;
-- Private bucket separate from the public listing catalogue.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('nucleo-valuation-photos','nucleo-valuation-photos',false,5242880,array['image/webp']);
create function nucleo.valuation_photo_allowed(p_name text,p_operation text)
returns boolean language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$ declare vid uuid; begin
 if p_name is null or p_name !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/(0[1-9]|1[0-9]|2[0-5])$' or p_operation not in ('read','write','delete') then return false;end if;
 vid:=split_part(p_name,'/',1)::uuid;
 return exists(select 1 from nucleo.property_valuations v join nucleo.valuation_contact_consents c on c.valuation_id=v.id
 where v.id=vid and v.organization_id is null and (
 (v.actor_id=auth.uid() and nucleo.valuation_actor(null) and (p_operation in ('read','delete') or (p_operation='write' and c.revoked_at is null)))
 or (p_operation='read' and c.revoked_at is null and c.recipient='nucleo' and nucleo.is_control_founder())
 ));
end $$;
revoke all on function nucleo.valuation_photo_allowed(text,text) from public,anon,authenticated;
grant execute on function nucleo.valuation_photo_allowed(text,text) to authenticated;
create function public.nucleo_valuation_photo_can_upload(p_id uuid,p_slot text)
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select coalesce(nucleo.valuation_photo_allowed(p_id::text||'/'||p_slot,'write'),false); $$;
revoke all on function public.nucleo_valuation_photo_can_upload(uuid,text) from public,anon,authenticated;
grant execute on function public.nucleo_valuation_photo_can_upload(uuid,text) to authenticated;
create policy nucleo_valuation_photo_select on storage.objects for select to authenticated using(bucket_id='nucleo-valuation-photos' and nucleo.valuation_photo_allowed(name,'read'));
create policy nucleo_valuation_photo_insert on storage.objects for insert to authenticated with check(bucket_id='nucleo-valuation-photos' and nucleo.valuation_photo_allowed(name,'write'));
create policy nucleo_valuation_photo_delete on storage.objects for delete to authenticated using(bucket_id='nucleo-valuation-photos' and nucleo.valuation_photo_allowed(name,'delete'));

create or replace function public.nucleo_valuation_history(p_org uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.valuation_actor(p_org) then raise exception 'valuation unavailable' using errcode='42501';end if;
 return (select coalesce(jsonb_agg(to_jsonb(x) order by x.created_at desc),'[]'::jsonb) from (
 select v.id,v.criteria,v.report,v.created_at,case when c.valuation_id is null then null else jsonb_build_object('recipient',c.recipient,'agency_id',c.agency_id,'granted_at',c.granted_at,'revoked_at',c.revoked_at) end consent,
 (select coalesce(jsonb_agg(split_part(o.name,'/',2) order by o.name),'[]'::jsonb) from storage.objects o where o.bucket_id='nucleo-valuation-photos' and o.name ~ ('^'||v.id::text||'/(0[1-9]|1[0-9]|2[0-5])$')) photos
 from nucleo.property_valuations v left join nucleo.valuation_contact_consents c on c.valuation_id=v.id
 where v.actor_id=auth.uid() and v.organization_id is not distinct from p_org order by v.created_at desc,v.id limit 30
 ) x);
end $$;

create function public.nucleo_control_valuation_queue_v2(p_page integer,p_q text)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.is_control_founder() then raise exception 'control unavailable' using errcode='42501';end if;
 if p_page is null or p_page not between 1 and 1000000 or p_q is null or char_length(p_q)>160 then raise exception 'invalid queue filters' using errcode='22023';end if;
 return (with matched as (
 select v.id,p.display_name as name,u.email,c.phone,v.criteria,v.report,v.created_at,c.granted_at
 from nucleo.valuation_contact_consents c join nucleo.property_valuations v on v.id=c.valuation_id join auth.users u on u.id=v.actor_id join nucleo.profiles p on p.user_id=u.id
 where c.revoked_at is null and c.recipient='nucleo' and v.organization_id is null
 and (p_q='' or position(nucleo.public_fold(btrim(p_q)) in nucleo.public_fold(p.display_name||' '||coalesce(u.email,'')||' '||coalesce(c.phone,'')||' '||coalesce(v.criteria->>'neighborhood','')||' '||coalesce(v.criteria->>'city','')))>0)
 ), selected as (select * from matched order by granted_at desc,id limit 25 offset (p_page-1)*25)
 select jsonb_build_object('total',(select count(*) from nucleo.property_valuations where organization_id is null),
 'authorized',(select count(*) from nucleo.valuation_contact_consents where revoked_at is null and recipient='nucleo'),
 'matched',(select count(*) from matched),'page',p_page,
 'items',(select coalesce(jsonb_agg(to_jsonb(q)||jsonb_build_object('photos',(select coalesce(jsonb_agg(split_part(o.name,'/',2) order by o.name),'[]'::jsonb) from storage.objects o where o.bucket_id='nucleo-valuation-photos' and o.name ~ ('^'||q.id::text||'/(0[1-9]|1[0-9]|2[0-5])$'))) order by q.granted_at desc,q.id),'[]'::jsonb) from selected q)));
end $$;
revoke all on function public.nucleo_valuation_create_v2(uuid,text,text,text,text,text,numeric,integer,integer,integer,boolean,text,jsonb),public.nucleo_control_valuation_queue_v2(integer,text) from public,anon,authenticated;
grant execute on function public.nucleo_valuation_create_v2(uuid,text,text,text,text,text,numeric,integer,integer,integer,boolean,text,jsonb),public.nucleo_control_valuation_queue_v2(integer,text) to authenticated;
commit;
