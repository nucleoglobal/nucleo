begin;
alter table nucleo.property_valuations add column archived_at timestamptz;
create table nucleo.valuation_archive_events (
 id bigint generated always as identity primary key,
 valuation_id uuid not null references nucleo.property_valuations(id) on delete cascade,
 actor_id uuid not null references auth.users(id),
 archived boolean not null,
 occurred_at timestamptz not null default now()
);
alter table nucleo.valuation_archive_events enable row level security;
revoke all on nucleo.valuation_archive_events from public,anon,authenticated;
create function public.nucleo_control_valuation_archive(p_id uuid,p_archive boolean)
returns boolean language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ declare changed uuid; begin
 if not nucleo.is_control_founder() then raise exception 'control unavailable' using errcode='42501';end if;
 if p_id is null or p_archive is null then raise exception 'invalid request' using errcode='22023';end if;
 update nucleo.property_valuations v set archived_at=case when p_archive then now() else null end
 where v.id=p_id and v.organization_id is null and (v.archived_at is not null)<>p_archive
 and exists(select 1 from nucleo.valuation_contact_consents c where c.valuation_id=v.id and c.recipient='nucleo' and c.revoked_at is null)
 returning v.id into changed;
 if changed is not null then
  insert into nucleo.valuation_archive_events(valuation_id,actor_id,archived) values(changed,auth.uid(),p_archive);
  return true;
 end if;
 return exists(select 1 from nucleo.property_valuations v join nucleo.valuation_contact_consents c on c.valuation_id=v.id
 where v.id=p_id and v.organization_id is null and (v.archived_at is not null)=p_archive and c.recipient='nucleo' and c.revoked_at is null);
end $$;
create function public.nucleo_control_valuation_queue_v3(p_page integer,p_q text,p_archived boolean)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.is_control_founder() then raise exception 'control unavailable' using errcode='42501';end if;
 if p_archived is null or p_page is null or p_page not between 1 and 1000000 or p_q is null or char_length(p_q)>160 then raise exception 'invalid queue filters' using errcode='22023';end if;
 return (with matched as (
 select v.id,p.display_name as name,u.email,c.phone,v.criteria,v.report,v.created_at,c.granted_at,v.archived_at
 from nucleo.valuation_contact_consents c join nucleo.property_valuations v on v.id=c.valuation_id join auth.users u on u.id=v.actor_id join nucleo.profiles p on p.user_id=u.id
 where c.revoked_at is null and c.recipient='nucleo' and v.organization_id is null and (v.archived_at is not null)=p_archived
 and (p_q='' or position(nucleo.public_fold(btrim(p_q)) in nucleo.public_fold(p.display_name||' '||coalesce(u.email,'')||' '||coalesce(c.phone,'')||' '||coalesce(v.criteria->>'neighborhood','')||' '||coalesce(v.criteria->>'city','')))>0)
 ), selected as (select * from matched order by granted_at desc,id limit 25 offset (p_page-1)*25)
 select jsonb_build_object('total',(select count(*) from nucleo.property_valuations where organization_id is null),
 'authorized',(select count(*) from nucleo.valuation_contact_consents c join nucleo.property_valuations v on v.id=c.valuation_id where c.revoked_at is null and c.recipient='nucleo' and v.organization_id is null and v.archived_at is null),
 'archived',(select count(*) from nucleo.valuation_contact_consents c join nucleo.property_valuations v on v.id=c.valuation_id where c.revoked_at is null and c.recipient='nucleo' and v.organization_id is null and v.archived_at is not null),
 'matched',(select count(*) from matched),'page',p_page,
 'items',(select coalesce(jsonb_agg(to_jsonb(q)||jsonb_build_object('photos',(select coalesce(jsonb_agg(split_part(o.name,'/',2) order by o.name),'[]'::jsonb) from storage.objects o where o.bucket_id='nucleo-valuation-photos' and o.name ~ ('^'||q.id::text||'/(0[1-9]|1[0-9]|2[0-5])$'))) order by q.granted_at desc,q.id),'[]'::jsonb) from selected q)));
end $$;

create or replace function public.nucleo_control_valuation_queue_v2(p_page integer,p_q text)
returns jsonb language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select public.nucleo_control_valuation_queue_v3(p_page,p_q,false); $$;
revoke all on function public.nucleo_control_valuation_archive(uuid,boolean),public.nucleo_control_valuation_queue_v3(integer,text,boolean) from public,anon,authenticated;
grant execute on function public.nucleo_control_valuation_archive(uuid,boolean),public.nucleo_control_valuation_queue_v3(integer,text,boolean) to authenticated;
commit;
