begin;
-- Private requests belong to the platform, NOT to real estate organizations.
create table nucleo.credit_requests(
 id uuid primary key default gen_random_uuid(),
 customer_id uuid not null references auth.users(id),
 kind text not null check(kind in ('financing','equity')),
 name text not null, email text not null,
 phone text not null check(phone ~ '^[0-9]{10,11}$'),
 city text not null check(char_length(city) between 2 and 120),
 property_cents bigint not null check(property_cents between 1 and 100000000000),
 requested_cents bigint not null check(requested_cents between 1 and property_cents),
 goal text not null check(char_length(goal) between 2 and 120),
 status text not null default 'new' check(status in ('new','contacted','analysis','closed','lost','archived')),
 responsible text not null default '' check(char_length(responsible)<=100),
 note text not null default '' check(char_length(note)<=1000),
 revision bigint not null default 0,
 consent_version text not null default 'credit-contact-v1',
 consent_at timestamptz not null default now(),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create index credit_requests_queue on nucleo.credit_requests(kind,status,created_at desc,id);
create index credit_requests_customer on nucleo.credit_requests(customer_id,created_at desc);
create unique index credit_requests_open on nucleo.credit_requests(customer_id,kind) where status in ('new','contacted','analysis');
create table nucleo.credit_request_events(
 id uuid primary key default gen_random_uuid(), request_id uuid not null references nucleo.credit_requests(id),
 actor_id uuid not null references auth.users(id), status text not null, occurred_at timestamptz not null default now()
);
alter table nucleo.credit_requests enable row level security;
alter table nucleo.credit_request_events enable row level security;
revoke all on nucleo.credit_requests,nucleo.credit_request_events from public,anon,authenticated,service_role;

create function public.nucleo_credit_request(p_kind text,p_phone text,p_city text,p_property_cents bigint,p_requested_cents bigint,p_goal text,p_consent boolean)
returns uuid language plpgsql security definer set search_path=pg_catalog,nucleo as $$
declare subject uuid:=auth.uid(); customer_name text; customer_email text; result_id uuid;
begin
 if not nucleo.reputation_registered() or p_consent is distinct from true then raise exception 'registration and consent required' using errcode='42501';end if;
 if p_kind is null or p_kind not in ('financing','equity') or p_phone is null or p_phone !~ '^[0-9]{10,11}$' or p_city is null or char_length(btrim(p_city)) not between 2 and 120 or p_property_cents is null or p_property_cents not between 1 and 100000000000 or p_requested_cents is null or p_requested_cents not between 1 and p_property_cents or p_goal is null or char_length(btrim(p_goal)) not between 2 and 120 then raise exception 'invalid request' using errcode='22023';end if;
 select p.display_name,u.email into customer_name,customer_email from nucleo.profiles p join auth.users u on u.id=p.user_id where p.user_id=subject;
 if customer_name is null or customer_email is null then raise exception 'profile required' using errcode='42501';end if;
 perform pg_advisory_xact_lock(hashtextextended(subject::text,54054));
 if exists(select 1 from nucleo.credit_requests c where c.customer_id=subject and c.kind=p_kind and c.status in ('new','contacted','analysis')) then raise exception 'existing request' using errcode='23505';end if;
 if (select count(*) from nucleo.credit_requests c where c.customer_id=subject and c.created_at>now()-interval '1 day')>=4 then raise exception 'request limit' using errcode='54000';end if;
 insert into nucleo.credit_requests(customer_id,kind,name,email,phone,city,property_cents,requested_cents,goal) values(subject,p_kind,customer_name,customer_email,p_phone,btrim(p_city),p_property_cents,p_requested_cents,btrim(p_goal)) returning id into result_id;
 insert into nucleo.credit_request_events(request_id,actor_id,status) values(result_id,subject,'new');
 return result_id;
end $$;

create function public.nucleo_control_credit_queue(p_kind text,p_status text,p_q text,p_page integer)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo as $$
begin
 if not nucleo.is_control_founder() then raise exception 'control unavailable' using errcode='42501';end if;
 if p_kind is null or p_kind not in ('all','financing','equity') or p_status is null or p_status not in ('active','all','new','contacted','analysis','closed','lost','archived') or p_q is null or char_length(p_q)>160 or p_page is null or p_page not between 1 and 1000000 then raise exception 'invalid filters' using errcode='22023';end if;
 return (with matching as (
 select c.id,c.kind,c.name,c.email,c.phone,c.city,c.property_cents,c.requested_cents,c.goal,c.status,c.responsible,c.note,c.revision,c.created_at,c.consent_at
 from nucleo.credit_requests c where (p_kind='all' or c.kind=p_kind)
 and (p_status='all' or (p_status='active' and c.status in ('new','contacted','analysis')) or c.status=p_status)
 and (btrim(p_q)='' or position(lower(btrim(p_q)) in lower(c.name||' '||c.email||' '||c.phone||' '||c.city))>0)
 ), paged as (select * from matching order by created_at desc,id limit 25 offset ((p_page::bigint-1)*25))
 select jsonb_build_object('total',(select count(*) from matching),'page',p_page,'items',coalesce((select jsonb_agg(to_jsonb(p) order by p.created_at desc,p.id) from paged p),'[]'::jsonb)));
end $$;

create function public.nucleo_control_credit_update(p_id uuid,p_revision bigint,p_status text,p_responsible text,p_note text)
returns boolean language plpgsql security definer set search_path=pg_catalog,nucleo as $$
begin
 if not nucleo.is_control_founder() then raise exception 'control unavailable' using errcode='42501';end if;
 if p_id is null or p_revision is null or p_status is null or p_status not in ('new','contacted','analysis','closed','lost','archived') or p_responsible is null or char_length(p_responsible)>100 or p_note is null or char_length(p_note)>1000 then raise exception 'invalid update' using errcode='22023';end if;
 update nucleo.credit_requests c set status=p_status,responsible=btrim(p_responsible),note=btrim(p_note),revision=c.revision+1,updated_at=now() where c.id=p_id and c.revision=p_revision;
 if not found then return false;end if;
 insert into nucleo.credit_request_events(request_id,actor_id,status) values(p_id,auth.uid(),p_status);
 return true;
end $$;
revoke all on function public.nucleo_credit_request(text,text,text,bigint,bigint,text,boolean),public.nucleo_control_credit_queue(text,text,text,integer),public.nucleo_control_credit_update(uuid,bigint,text,text,text) from public,anon,authenticated;
grant execute on function public.nucleo_credit_request(text,text,text,bigint,bigint,text,boolean),public.nucleo_control_credit_queue(text,text,text,integer),public.nucleo_control_credit_update(uuid,bigint,text,text,text) to authenticated;
commit;
