begin;
-- A deal is a negotiation of one existing customer/lead and one existing listing.
alter table nucleo.flow_leads add constraint flow_lead_org_id_unique unique(organization_id,id);
create table nucleo.commercial_deals(
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null,
 lead_id uuid not null,
 listing_id uuid not null,
 purpose text not null check(purpose in ('sale','rent')),
 listing_title text not null,
 reference_code text not null,
 state text not null default 'open' check(state in ('open','closed','cancelled')),
 final_cents bigint check(final_cents between 1 and 999999999999),
 closed_on date,
 revision bigint not null default 0,
 created_by uuid not null references auth.users(id),
 created_at timestamptz not null default clock_timestamp(),
 updated_at timestamptz not null default clock_timestamp(),
 foreign key(organization_id,lead_id) references nucleo.flow_leads(organization_id,id),
 foreign key(organization_id,listing_id) references nucleo.listings(organization_id,id),
 unique(organization_id,lead_id,listing_id),
 check((state='closed' and final_cents is not null and closed_on is not null) or (state<>'closed' and final_cents is null and closed_on is null))
);
create index commercial_deals_recent on nucleo.commercial_deals(organization_id,updated_at desc,id);
create table nucleo.commercial_deal_items(
 id uuid primary key default gen_random_uuid(),
 deal_id uuid not null references nucleo.commercial_deals(id),
 kind text not null check(kind in ('visit','proposal')),
 state text not null,
 scheduled_at timestamptz,
 amount_cents bigint check(amount_cents between 1 and 999999999999),
 note text not null default '' check(char_length(note)<=2000),
 created_at timestamptz not null default clock_timestamp(),
 updated_at timestamptz not null default clock_timestamp(),
 check((kind='visit' and state in ('scheduled','completed','cancelled') and scheduled_at is not null and amount_cents is null)
 or (kind='proposal' and state in ('sent','accepted','rejected','withdrawn') and amount_cents is not null and scheduled_at is null))
);
create index commercial_deal_items_recent on nucleo.commercial_deal_items(deal_id,created_at desc,id);
create table nucleo.commercial_deal_events(
 id uuid primary key default gen_random_uuid(),
 deal_id uuid not null references nucleo.commercial_deals(id),
 actor_id uuid not null references auth.users(id),
 event text not null,
 before_data jsonb,
 after_data jsonb,
 occurred_at timestamptz not null default clock_timestamp()
);
create index commercial_deal_events_recent on nucleo.commercial_deal_events(deal_id,occurred_at desc,id);
alter table nucleo.commercial_deals enable row level security;
alter table nucleo.commercial_deal_items enable row level security;
alter table nucleo.commercial_deal_events enable row level security;
revoke all on nucleo.commercial_deals,nucleo.commercial_deal_items,nucleo.commercial_deal_events from public,anon,authenticated;

create function public.nucleo_deal_candidate(p_org uuid,p_lead uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare m nucleo.organization_memberships; l nucleo.flow_leads;
begin
 m:=nucleo.crm_member(p_org);
 select fl.* into l from nucleo.flow_leads fl where fl.organization_id=p_org and fl.id=p_lead;
 if m.id is null or l.id is null or not nucleo.crm_visible(l,m) or coalesce(l.crm_responsible_member,l.assigned_member) is null then raise exception 'lead unavailable' using errcode='42501';end if;
 return jsonb_build_object('id',l.id,'name',l.name,'purpose',l.purpose,'reference',(select x.reference_code from nucleo.listings x where x.organization_id=p_org and x.id=l.listing_id));
end $$;

create function public.nucleo_deal_create(p_org uuid,p_lead uuid,p_reference text)
returns uuid language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare m nucleo.organization_memberships; l nucleo.flow_leads; p nucleo.listings; did uuid;
begin
 m:=nucleo.crm_member(p_org);
 if m.id is null then raise exception 'deals unavailable' using errcode='42501';end if;
 perform nucleo.lock_flow_org(p_org);
 m:=nucleo.crm_member(p_org);
 select fl.* into l from nucleo.flow_leads fl where fl.organization_id=p_org and fl.id=p_lead;
 if m.id is null or l.id is null or not nucleo.crm_visible(l,m) or coalesce(l.crm_responsible_member,l.assigned_member) is null then raise exception 'lead unavailable' using errcode='42501';end if;
 if p_reference is null or char_length(btrim(p_reference)) not between 1 and 30 then raise exception 'invalid property code' using errcode='22023';end if;
 select x.* into p from nucleo.listings x where x.organization_id=p_org and x.purpose=l.purpose and replace(x.reference_code,'-','')=regexp_replace(upper(btrim(p_reference)),'[[:space:]-]','','g')
 and (nucleo.can_read_draft(x.id) or exists(select 1 from nucleo.public_eligible_offers e where e.listing_id=x.id));
 if p.id is null then raise exception 'property unavailable' using errcode='42501';end if;
 select d.id into did from nucleo.commercial_deals d where d.organization_id=p_org and d.lead_id=l.id and d.listing_id=p.id;
 if did is not null then return did;end if;
 insert into nucleo.commercial_deals(organization_id,lead_id,listing_id,purpose,listing_title,reference_code,created_by)
 values(p_org,l.id,p.id,p.purpose,p.title,p.reference_code,auth.uid()) returning id into did;
 insert into nucleo.commercial_deal_events(deal_id,actor_id,event,after_data) values(did,auth.uid(),'created',jsonb_build_object('listing_id',p.id,'lead_id',l.id));
 return did;
end $$;

create function public.nucleo_deal_search(p_org uuid,p_view text,p_state text,p_query text,p_page int)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare m nucleo.organization_memberships;
begin
 m:=nucleo.crm_member(p_org);
 if m.id is null then raise exception 'deals unavailable' using errcode='42501';end if;
 if p_view is null or p_view not in ('all','mine','team') or p_state is null or p_state not in ('all','open','closed','cancelled','agenda') or p_query is null or char_length(p_query)>200 or p_page is null or p_page not between 1 and 1000000 then raise exception 'invalid filters' using errcode='22023';end if;
 return (with visible as (
 select d.id,d.lead_id,d.listing_id,d.listing_title,d.reference_code,d.purpose,d.state,d.final_cents,d.closed_on,d.updated_at,d.revision,l.name as customer,
 coalesce(pr.display_name,'') as responsible,tm.name as team_name,
 (select min(i.scheduled_at) from nucleo.commercial_deal_items i where i.deal_id=d.id and i.kind='visit' and i.state='scheduled') as next_visit,
 (select i.amount_cents from nucleo.commercial_deal_items i where i.deal_id=d.id and i.kind='proposal' order by i.created_at desc,i.id limit 1) as latest_proposal
 from nucleo.commercial_deals d join nucleo.flow_leads l on l.id=d.lead_id and l.organization_id=d.organization_id
 left join nucleo.organization_memberships r on r.organization_id=d.organization_id and r.id=coalesce(l.crm_responsible_member,l.assigned_member)
 left join nucleo.profiles pr on pr.user_id=r.user_id
 left join nucleo.organization_teams tm on tm.organization_id=d.organization_id and tm.id=l.team_id
 where d.organization_id=p_org and nucleo.crm_visible(l,m)
 and (p_view='all' or (p_view='mine' and r.id=m.id) or (p_view='team' and m.role_key in ('owner','administrator','manager') and nucleo.crm_team_access(p_org,l.team_id)))
 ), filtered as (
 select v.* from visible v where (p_state='all' or v.state=p_state or (p_state='agenda' and v.state='open' and v.next_visit is not null)) and (btrim(p_query)='' or position(nucleo.public_fold(btrim(p_query)) in nucleo.public_fold(v.customer||' '||v.reference_code||' '||v.listing_title||' '||v.responsible))>0)
 ), pg as (select f.* from filtered f order by case when p_state='agenda' then f.next_visit end asc,f.updated_at desc,f.id offset (p_page-1)*30 limit 30)
 select jsonb_build_object('total',(select count(*) from filtered),'counts',jsonb_build_object('all',count(*),'open',count(*) filter(where v.state='open'),'closed',count(*) filter(where v.state='closed'),'cancelled',count(*) filter(where v.state='cancelled'),'agenda',count(*) filter(where v.state='open' and v.next_visit is not null)),
 'items',(select coalesce(jsonb_agg(to_jsonb(pg) order by case when p_state='agenda' then pg.next_visit end asc,pg.updated_at desc,pg.id),'[]'::jsonb) from pg)) from visible v);
end $$;

create function public.nucleo_deal_detail(p_org uuid,p_deal uuid,p_page int)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare m nucleo.organization_memberships; d nucleo.commercial_deals; l nucleo.flow_leads;
begin
 m:=nucleo.crm_member(p_org);
 select x.* into d from nucleo.commercial_deals x where x.organization_id=p_org and x.id=p_deal;
 select fl.* into l from nucleo.flow_leads fl where fl.organization_id=p_org and fl.id=d.lead_id;
 if m.id is null or d.id is null or not nucleo.crm_visible(l,m) then raise exception 'deal unavailable' using errcode='42501';end if;
 if p_page is null or p_page not between 1 and 1000000 then raise exception 'invalid page' using errcode='22023';end if;
 return jsonb_build_object('id',d.id,'lead_id',d.lead_id,'listing_title',d.listing_title,'reference_code',d.reference_code,'customer',l.name,'purpose',d.purpose,'state',d.state,'revision',d.revision,'final_cents',d.final_cents,'closed_on',d.closed_on,
 'can_reopen',m.role_key in ('owner','administrator'),
 'events',(select coalesce(jsonb_agg(to_jsonb(ev) order by ev.occurred_at desc,ev.id),'[]'::jsonb) from (select e.id,e.event,e.occurred_at,coalesce(pr.display_name,'Membro') as actor,coalesce(e.after_data->>'operation_note','') as note from nucleo.commercial_deal_events e left join nucleo.profiles pr on pr.user_id=e.actor_id where e.deal_id=d.id order by e.occurred_at desc,e.id limit 30) ev),
 'total',(select count(*) from nucleo.commercial_deal_items i where i.deal_id=d.id),
 'items',(select coalesce(jsonb_agg(to_jsonb(x) order by x.created_at desc,x.id),'[]'::jsonb) from (select i.id,i.kind,i.state,i.scheduled_at,i.amount_cents,i.note,i.created_at from nucleo.commercial_deal_items i where i.deal_id=d.id order by i.created_at desc,i.id offset (p_page-1)*30 limit 30) x));
end $$;

-- All writes are serialized with organizational changes, revision checked, and attributed to the actual actor.
create function public.nucleo_deal_mutate(p_org uuid,p_deal uuid,p_revision bigint,p_op text,p_item uuid,p_state text,p_schedule timestamptz,p_amount bigint,p_note text,p_closed_on date)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare m nucleo.organization_memberships; d nucleo.commercial_deals; l nucleo.flow_leads; item_row nucleo.commercial_deal_items; previous_data jsonb; next_data jsonb;
begin
 m:=nucleo.crm_member(p_org);
 if m.id is null then raise exception 'deals unavailable' using errcode='42501';end if;
 perform nucleo.lock_flow_org(p_org);
 m:=nucleo.crm_member(p_org);
 select x.* into d from nucleo.commercial_deals x where x.organization_id=p_org and x.id=p_deal for update;
 select fl.* into l from nucleo.flow_leads fl where fl.organization_id=p_org and fl.id=d.lead_id;
 if m.id is null or d.id is null or not nucleo.crm_visible(l,m) then raise exception 'deal unavailable' using errcode='42501';end if;
 if d.revision is distinct from p_revision or p_note is null or char_length(p_note)>2000 then raise exception 'invalid or stale deal' using errcode='22023';end if;
 if p_op='reopen' then
  if m.role_key not in ('owner','administrator') or d.state='open' or char_length(btrim(p_note))<3 then raise exception 'reopen denied' using errcode='42501';end if;
  previous_data:=to_jsonb(d);
  update nucleo.commercial_deals set state='open',final_cents=null,closed_on=null where id=d.id returning to_jsonb(commercial_deals) into next_data;
 elsif d.state<>'open' then raise exception 'deal not open' using errcode='22023';
 elsif p_op in ('visit','proposal') then
  if (p_op='visit' and (p_schedule is null or not isfinite(p_schedule))) or (p_op='proposal' and (p_amount is null or p_amount not between 1 and 999999999999)) then raise exception 'invalid activity' using errcode='22023';end if;
  insert into nucleo.commercial_deal_items(deal_id,kind,state,scheduled_at,amount_cents,note)
  values(d.id,p_op,case when p_op='visit' then 'scheduled' else 'sent' end,case when p_op='visit' then p_schedule end,case when p_op='proposal' then p_amount end,p_note) returning to_jsonb(commercial_deal_items) into next_data;
 elsif p_op='item_state' then
  select i.* into item_row from nucleo.commercial_deal_items i where i.deal_id=d.id and i.id=p_item for update;
  if item_row.id is null or p_state is null or not ((item_row.kind='visit' and item_row.state='scheduled' and p_state in ('completed','cancelled')) or (item_row.kind='proposal' and item_row.state='sent' and p_state in ('accepted','rejected','withdrawn'))) then raise exception 'invalid activity transition' using errcode='22023';end if;
  previous_data:=to_jsonb(item_row);
  update nucleo.commercial_deal_items set state=p_state,updated_at=clock_timestamp() where id=item_row.id returning to_jsonb(commercial_deal_items) into next_data;
 elsif p_op in ('close','cancel') then
  if p_op='close' and (p_amount is null or p_amount not between 1 and 999999999999 or p_closed_on is null or not isfinite(p_closed_on) or p_closed_on>timezone('America/Sao_Paulo',now())::date) then raise exception 'invalid closing' using errcode='22023';end if;
  if p_op='cancel' and char_length(btrim(p_note))<3 then raise exception 'closure reason required' using errcode='22023';end if;
  previous_data:=to_jsonb(d);
  update nucleo.commercial_deals set state=case when p_op='close' then 'closed' else 'cancelled' end,final_cents=case when p_op='close' then p_amount end,closed_on=case when p_op='close' then p_closed_on end where id=d.id returning to_jsonb(commercial_deals) into next_data;
 else raise exception 'invalid operation' using errcode='22023';
 end if;
 update nucleo.commercial_deals set revision=revision+1,updated_at=clock_timestamp() where id=d.id;
 insert into nucleo.commercial_deal_events(deal_id,actor_id,event,before_data,after_data) values(d.id,auth.uid(),p_op,previous_data,coalesce(next_data,'{}'::jsonb)||jsonb_build_object('operation_note',p_note));
end $$;

revoke all on function public.nucleo_deal_candidate(uuid,uuid),public.nucleo_deal_create(uuid,uuid,text),public.nucleo_deal_search(uuid,text,text,text,int),public.nucleo_deal_detail(uuid,uuid,int),public.nucleo_deal_mutate(uuid,uuid,bigint,text,uuid,text,timestamptz,bigint,text,date) from public,anon,authenticated;
grant execute on function public.nucleo_deal_candidate(uuid,uuid),public.nucleo_deal_create(uuid,uuid,text),public.nucleo_deal_search(uuid,text,text,text,int),public.nucleo_deal_detail(uuid,uuid,int),public.nucleo_deal_mutate(uuid,uuid,bigint,text,uuid,text,timestamptz,bigint,text,date) to authenticated;
commit;
