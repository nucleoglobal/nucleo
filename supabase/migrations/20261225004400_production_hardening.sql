begin;
-- Consent is enforced at the database boundary, not only in the browser.
create table nucleo.portal_contact_consents (
 lead_id uuid primary key references nucleo.flow_leads(id),
 actor_id uuid not null references auth.users(id),
 organization_id uuid not null references nucleo.organizations(id),
 policy_version text not null check(policy_version='portal-contact-v1'),
 granted_at timestamptz not null default now()
);
alter table nucleo.portal_contact_consents enable row level security;
revoke all on nucleo.portal_contact_consents from public,anon,authenticated;
alter function public.nucleo_crm_portal_interest(uuid,uuid,text,text) set schema nucleo;
revoke all on function nucleo.nucleo_crm_portal_interest(uuid,uuid,text,text) from public,anon,authenticated;
create function public.nucleo_crm_portal_interest(p_group uuid,p_org uuid,p_purpose text,p_contact text,p_accept_contact boolean)
returns uuid language plpgsql security definer set search_path=pg_catalog,nucleo as $$
declare lead uuid;
begin
 if p_accept_contact is distinct from true or auth.uid() is null then raise exception 'contact authorization required' using errcode='42501';end if;
 lead:=nucleo.nucleo_crm_portal_interest(p_group,p_org,p_purpose,p_contact);
 if not exists(select 1 from nucleo.flow_leads l where l.id=lead and l.organization_id=p_org and l.customer_user_id=auth.uid() and l.source='Portal' and l.contact=btrim(p_contact)) then
  raise exception 'contact differs from existing request' using errcode='22023';
 end if;
 insert into nucleo.portal_contact_consents(lead_id,actor_id,organization_id,policy_version)
 values(lead,auth.uid(),p_org,'portal-contact-v1') on conflict(lead_id) do nothing;
 return lead;
end $$;
revoke all on function public.nucleo_crm_portal_interest(uuid,uuid,text,text,boolean) from public,anon,authenticated;
grant execute on function public.nucleo_crm_portal_interest(uuid,uuid,text,text,boolean) to authenticated;

-- Deferred valuations are released by a founder after review, never invented
-- or automatically sent to the customer. The released report is immutable.
create table nucleo.valuation_deliveries (
 valuation_id uuid primary key references nucleo.property_valuations(id),
 actor_id uuid not null references auth.users(id),
 report jsonb not null,
 delivered_at timestamptz not null default now()
);
alter table nucleo.valuation_deliveries enable row level security;
revoke all on nucleo.valuation_deliveries from public,anon,authenticated;
create function public.nucleo_control_valuation_deliver(p_id uuid,p_low bigint,p_mid bigint,p_high bigint,p_note text)
returns boolean language plpgsql security definer set search_path=pg_catalog,nucleo as $$
declare v nucleo.property_valuations; final_report jsonb;
begin
 if not nucleo.is_control_founder() then raise exception 'control unavailable' using errcode='42501';end if;
 if p_note is null or char_length(btrim(p_note)) not between 10 and 2000 then raise exception 'review note required' using errcode='22023';end if;
 select * into v from nucleo.property_valuations where id=p_id and organization_id is null and archived_at is null for update;
 if v.id is null then raise exception 'valuation unavailable' using errcode='42501';end if;
 perform 1 from nucleo.valuation_contact_consents c where c.valuation_id=v.id and c.recipient='nucleo' and c.revoked_at is null for update;
 if not found then raise exception 'valuation unavailable' using errcode='42501';end if;
 if exists(select 1 from nucleo.valuation_deliveries d where d.valuation_id=v.id) then return false;end if;
 if p_low is null and p_mid is null and p_high is null then
  if v.report->>'status' is distinct from 'estimated' or coalesce((v.report->>'sample_count')::int,0)<5 then raise exception 'reviewed estimate required' using errcode='22023';end if;
  final_report:=v.report||jsonb_build_object('review_note',btrim(p_note));
 else
  if p_low is null or p_mid is null or p_high is null or p_low<=0 or p_low>p_mid or p_mid>p_high or p_high>100000000000 then raise exception 'invalid reviewed range' using errcode='22023';end if;
  final_report:=jsonb_build_object('method','manual-reviewed-v1','status','estimated','sample_count',0,'low_cents',p_low,'mid_cents',p_mid,'high_cents',p_high,'sqm_cents',round(p_mid::numeric/(v.criteria->>'area')::numeric),'comparables','[]'::jsonb,'review_note',btrim(p_note));
 end if;
 insert into nucleo.valuation_deliveries(valuation_id,actor_id,report) values(v.id,auth.uid(),final_report);
 return true;
end $$;
revoke all on function public.nucleo_control_valuation_deliver(uuid,bigint,bigint,bigint,text) from public,anon,authenticated;
grant execute on function public.nucleo_control_valuation_deliver(uuid,bigint,bigint,bigint,text) to authenticated;

create or replace function public.nucleo_valuation_history(p_org uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.valuation_actor(p_org) then raise exception 'valuation unavailable' using errcode='42501';end if;
 return (select coalesce(jsonb_agg(to_jsonb(x) order by x.created_at desc),'[]'::jsonb) from (
 select v.id,v.criteria,case when p_org is null then d.report else v.report end as report,v.created_at,d.delivered_at,case when c.valuation_id is null then null else jsonb_build_object('recipient',c.recipient,'agency_id',c.agency_id,'granted_at',c.granted_at,'revoked_at',c.revoked_at) end consent,
 (select coalesce(jsonb_agg(split_part(o.name,'/',2) order by o.name),'[]'::jsonb) from storage.objects o where o.bucket_id='nucleo-valuation-photos' and o.name ~ ('^'||v.id::text||'/(0[1-9]|1[0-9]|2[0-5])$')) photos
 from nucleo.property_valuations v left join nucleo.valuation_contact_consents c on c.valuation_id=v.id left join nucleo.valuation_deliveries d on d.valuation_id=v.id
 where v.actor_id=auth.uid() and v.organization_id is not distinct from p_org order by v.created_at desc,v.id limit 30
 ) x);
end $$;


create or replace function public.nucleo_control_valuation_queue_v3(p_page integer,p_q text,p_archived boolean)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.is_control_founder() then raise exception 'control unavailable' using errcode='42501';end if;
 if p_archived is null or p_page is null or p_page not between 1 and 1000000 or p_q is null or char_length(p_q)>160 then raise exception 'invalid queue filters' using errcode='22023';end if;
 return (with matched as (
 select v.id,p.display_name as name,u.email,c.phone,v.criteria,v.report,v.created_at,c.granted_at,v.archived_at,d.delivered_at,d.report as delivered_report
 from nucleo.valuation_contact_consents c join nucleo.property_valuations v on v.id=c.valuation_id join auth.users u on u.id=v.actor_id join nucleo.profiles p on p.user_id=u.id left join nucleo.valuation_deliveries d on d.valuation_id=v.id
 where c.revoked_at is null and c.recipient='nucleo' and v.organization_id is null and (v.archived_at is not null)=p_archived
 and (p_q='' or position(nucleo.public_fold(btrim(p_q)) in nucleo.public_fold(p.display_name||' '||coalesce(u.email,'')||' '||coalesce(c.phone,'')||' '||coalesce(v.criteria->>'neighborhood','')||' '||coalesce(v.criteria->>'city','')))>0)
 ), selected as (select * from matched order by granted_at desc,id limit 25 offset (p_page-1)*25)
 select jsonb_build_object('total',(select count(*) from nucleo.property_valuations where organization_id is null),
 'authorized',(select count(*) from nucleo.valuation_contact_consents c join nucleo.property_valuations v on v.id=c.valuation_id where c.revoked_at is null and c.recipient='nucleo' and v.organization_id is null and v.archived_at is null),
 'archived',(select count(*) from nucleo.valuation_contact_consents c join nucleo.property_valuations v on v.id=c.valuation_id where c.revoked_at is null and c.recipient='nucleo' and v.organization_id is null and v.archived_at is not null),
 'matched',(select count(*) from matched),'page',p_page,
 'items',(select coalesce(jsonb_agg(to_jsonb(q)||jsonb_build_object('photos',(select coalesce(jsonb_agg(split_part(o.name,'/',2) order by o.name),'[]'::jsonb) from storage.objects o where o.bucket_id='nucleo-valuation-photos' and o.name ~ ('^'||q.id::text||'/(0[1-9]|1[0-9]|2[0-5])$'))) order by q.granted_at desc,q.id),'[]'::jsonb) from selected q)));
end $$;


commit;
