begin;
-- Private reports; the only comparable source in this version is eligible public offers.
create table nucleo.property_valuations (
 id uuid primary key default gen_random_uuid(),
 actor_id uuid not null references auth.users(id) on delete cascade,
 organization_id uuid references nucleo.organizations(id),
 criteria jsonb not null,
 report jsonb not null,
 created_at timestamptz not null default now()
);
create index property_valuations_actor_idx on nucleo.property_valuations(actor_id,created_at desc);
create table nucleo.valuation_contact_consents (
 valuation_id uuid primary key references nucleo.property_valuations(id) on delete cascade,
 recipient text not null check(recipient in ('nucleo','agency')),
 agency_id uuid references nucleo.organizations(id),
 phone text check(phone is null or phone ~ '^[0-9+ ()-]{8,24}$'),
 policy_version text not null check(policy_version='valuation-contact-v1'),
 granted_at timestamptz not null default now(),
 revoked_at timestamptz,
 check((recipient='agency')=(agency_id is not null))
);
alter table nucleo.property_valuations enable row level security;
alter table nucleo.valuation_contact_consents enable row level security;
revoke all on nucleo.property_valuations,nucleo.valuation_contact_consents from public,anon,authenticated;
create function nucleo.valuation_actor(p_org uuid)
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$
 select exists(select 1 from auth.users u join nucleo.account_registrations a on a.user_id=u.id
 where u.id=auth.uid() and u.email_confirmed_at is not null)
 and (p_org is null or exists(select 1 from nucleo.organization_memberships m join nucleo.organizations o on o.id=m.organization_id
 where m.user_id=auth.uid() and m.organization_id=p_org and m.state='active' and o.state='active' and m.role_key in ('owner','administrator','manager','agent')));
$$;
create function public.nucleo_valuation_create(p_org uuid,p_category text,p_purpose text,p_city text,p_uf text,p_neighborhood text,p_area numeric,p_beds integer,p_parking integer,p_suites integer,p_accept_contact boolean,p_phone text)
returns jsonb language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare rid uuid; report jsonb; criteria jsonb;
begin
 if not nucleo.valuation_actor(p_org) then raise exception 'valuation unavailable' using errcode='42501';end if;
 if (p_org is null and p_accept_contact is distinct from true) or (p_org is not null and (p_accept_contact is distinct from false or p_phone is not null))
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
 insert into nucleo.valuation_contact_consents(valuation_id,recipient,phone,policy_version) values(rid,'nucleo',p_phone,'valuation-contact-v1');
 end if;
 return jsonb_build_object('id',rid,'criteria',criteria,'report',report,'created_at',now(),'consent',case when p_org is null then jsonb_build_object('recipient','nucleo','granted_at',now(),'revoked_at',null) else null end);
end $$;
create function public.nucleo_valuation_history(p_org uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.valuation_actor(p_org) then raise exception 'valuation unavailable' using errcode='42501';end if;
 return (select coalesce(jsonb_agg(to_jsonb(x) order by x.created_at desc),'[]'::jsonb) from (
 select v.id,v.criteria,v.report,v.created_at,case when c.valuation_id is null then null else jsonb_build_object('recipient',c.recipient,'agency_id',c.agency_id,'granted_at',c.granted_at,'revoked_at',c.revoked_at) end consent
 from nucleo.property_valuations v left join nucleo.valuation_contact_consents c on c.valuation_id=v.id
 where v.actor_id=auth.uid() and v.organization_id is not distinct from p_org order by v.created_at desc limit 30
 ) x);
end $$;
-- No third-party disclosure endpoint is exposed; referrals require a separate approved workflow.
create function public.nucleo_valuation_revoke(p_id uuid)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.valuation_actor(null) or not exists(select 1 from nucleo.property_valuations v where v.id=p_id and v.actor_id=auth.uid() and v.organization_id is null)
 then raise exception 'valuation unavailable' using errcode='42501';end if;
 update nucleo.valuation_contact_consents set revoked_at=now(),phone=null where valuation_id=p_id and revoked_at is null;
end $$;
-- Founder gets aggregate acquisition metrics and contact details exclusively for opted-in Núcleo requests.
-- Agency requests remain queued without disclosure until the named-recipient CRM workflow is homologated.
create function public.nucleo_control_valuation_queue()
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.is_control_founder() then raise exception 'control unavailable' using errcode='42501';end if;
 return jsonb_build_object('total',(select count(*) from nucleo.property_valuations where organization_id is null),
 'authorized',(select count(*) from nucleo.valuation_contact_consents where revoked_at is null),
 'agency_pending',(select count(*) from nucleo.valuation_contact_consents where revoked_at is null and recipient='agency'),
 'items',(select coalesce(jsonb_agg(to_jsonb(q) order by q.granted_at desc),'[]'::jsonb) from (
 select v.id,p.display_name as name,u.email,c.phone,v.criteria,c.granted_at
 from nucleo.valuation_contact_consents c join nucleo.property_valuations v on v.id=c.valuation_id join auth.users u on u.id=v.actor_id join nucleo.profiles p on p.user_id=u.id
 where c.revoked_at is null and c.recipient='nucleo' and v.organization_id is null order by c.granted_at desc limit 100
 ) q));
end $$;
revoke all on function nucleo.valuation_actor(uuid),public.nucleo_valuation_create(uuid,text,text,text,text,text,numeric,integer,integer,integer,boolean,text),public.nucleo_valuation_history(uuid),public.nucleo_valuation_revoke(uuid),public.nucleo_control_valuation_queue() from public,anon,authenticated;
grant execute on function public.nucleo_valuation_create(uuid,text,text,text,text,text,numeric,integer,integer,integer,boolean,text),public.nucleo_valuation_history(uuid),public.nucleo_valuation_revoke(uuid),public.nucleo_control_valuation_queue() to authenticated;
commit;
