begin;
-- The inbox is derived from authoritative business records, not browser-generated alerts.
-- Read state belongs to the individual membership and never grants access to the source.
create table nucleo.notification_reads(
 organization_id uuid not null,
 member_id uuid not null,
 notification_key text not null check(char_length(notification_key) between 1 and 160),
 read_at timestamptz not null default clock_timestamp(),
 primary key(organization_id,member_id,notification_key),
 foreign key(organization_id,member_id) references nucleo.organization_memberships(organization_id,id)
);
alter table nucleo.notification_reads enable row level security;
revoke all on nucleo.notification_reads from public,anon,authenticated;

create index notification_lead_org_pending on nucleo.flow_leads(organization_id,created_at,id) where crm_stage='new' and first_contact_at is null;
create index notification_deal_item_state on nucleo.commercial_deal_items(deal_id,kind,state,scheduled_at);
create index notification_finance_payment on nucleo.finance_movements(organization_id,allocation_id,created_at desc) where kind='payment' and reversed_at is null;

create function nucleo.notification_member(p_org uuid)
returns nucleo.organization_memberships language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select m from nucleo.organization_memberships m where m.organization_id=p_org and m.user_id=auth.uid() and m.state='active' and nucleo.is_active_member(p_org); $$;

-- Active pendencies are retained regardless of age; completed source events are shown for 30 days.
-- Reminder timing (24h before a visit/return) is informational, not a business cutoff.
create function nucleo.notification_candidates(p_org uuid)
returns table(notification_key text,category text,title text,description text,occurred_at timestamptz,urgent boolean,active boolean,target_kind text,target_id uuid)
language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare actor nucleo.organization_memberships; clock_now timestamptz:=statement_timestamp(); recent_since timestamptz:=statement_timestamp()-interval '30 days'; fin_level text;
begin
 actor:=nucleo.notification_member(p_org);
 if actor.id is null then raise exception 'notifications unavailable' using errcode='42501';end if;
 fin_level:=nucleo.finance_level(p_org);
 return query
 with visible_leads as (
  select l.id,l.name,l.created_at,l.first_contact_at,l.crm_stage,l.crm_updated_at,l.next_action_at,l.team_id,
   coalesce(l.crm_responsible_member,l.assigned_member) as responsible_id,coalesce(pr.display_name,'') as responsible_name
  from nucleo.flow_leads l left join nucleo.organization_memberships m on m.organization_id=l.organization_id and m.id=coalesce(l.crm_responsible_member,l.assigned_member)
  left join nucleo.profiles pr on pr.user_id=m.user_id
  where l.organization_id=p_org and actor.role_key in ('owner','administrator','manager','agent') and nucleo.crm_visible(l,actor)
 ), visible_deals as (
  select d.id,d.state,d.listing_title,l.name,l.responsible_id,d.closed_on,d.updated_at
  from nucleo.commercial_deals d join visible_leads l on l.id=d.lead_id where d.organization_id=p_org
 ), candidates as (
  select ('lead-new:'||l.id::text) as nkey,'crm'::text as ncategory,'Novo atendimento'::text as ntitle,
   l.name||' · lead atribuído a você' as ndesc,l.created_at as ntime,false as nurgent,(l.crm_stage='new' and l.first_contact_at is null) as nactive,'lead'::text as nkind,l.id as nid
  from visible_leads l where l.responsible_id=actor.id and (l.created_at>=recent_since or (l.crm_stage='new' and l.first_contact_at is null))
  union all
  select 'lead-overdue:'||l.id::text,'crm',case when l.crm_stage='new' and l.first_contact_at is null then 'Lead sem atendimento' else 'Atraso de atendimento registrado' end,
   l.name||case when l.responsible_id is null then ' · sem responsável' when l.responsible_id=actor.id then ' · prazo de 15 minutos' else ' · '||coalesce(nullif(l.responsible_name,''),'Responsável atribuído') end,
   l.created_at+interval '15 minutes',(l.crm_stage='new' and l.first_contact_at is null),(l.crm_stage='new' and l.first_contact_at is null),'lead',l.id
  from visible_leads l where l.created_at+interval '15 minutes'<=clock_now
   and ((l.crm_stage='new' and l.first_contact_at is null) or (l.first_contact_at>l.created_at+interval '15 minutes' and l.first_contact_at>=recent_since))
  union all
  select 'lead-return:'||l.id::text||':'||extract(epoch from l.next_action_at)::bigint::text,'crm',
   case when l.next_action_at<clock_now then 'Retorno em atraso' else 'Retorno programado' end,l.name,l.next_action_at-interval '24 hours',
   l.next_action_at<clock_now,true,'lead',l.id
  from visible_leads l where l.responsible_id=actor.id and l.crm_stage not in ('won','lost') and l.next_action_at is not null and isfinite(l.next_action_at) and l.next_action_at<=clock_now+interval '24 hours'
  union all
  select 'visit:'||i.id::text,'deals',case when i.state='scheduled' and d.state='open' and i.scheduled_at<clock_now then 'Visita pendente de atualização' when i.state='scheduled' and d.state='open' then 'Visita agendada' when i.state='completed' then 'Visita realizada' else 'Visita encerrada' end,
   d.name||' · '||d.listing_title,i.scheduled_at-interval '24 hours',
   (i.state='scheduled' and d.state='open' and i.scheduled_at<clock_now),(i.state='scheduled' and d.state='open'),'deal',d.id
  from visible_deals d join nucleo.commercial_deal_items i on i.deal_id=d.id and i.kind='visit'
  where i.scheduled_at<=clock_now+interval '24 hours' and ((i.state='scheduled' and d.state='open') or i.updated_at>=recent_since)
  union all
  select 'proposal:'||i.id::text||':'||i.state,'deals',case i.state when 'sent' then case when d.state='open' then 'Proposta aguardando retorno' else 'Proposta registrada' end when 'accepted' then 'Proposta aceita' when 'rejected' then 'Proposta recusada' else 'Proposta retirada' end,
   d.name||' · '||d.listing_title,i.updated_at,false,(i.state='sent' and d.state='open'),'deal',d.id
  from visible_deals d join nucleo.commercial_deal_items i on i.deal_id=d.id and i.kind='proposal'
  where (i.state='sent' and d.state='open') or i.updated_at>=recent_since
  union all
  select 'finance-pending:'||d.id::text||':'||d.revision::text,'finance','Negócio aguardando aprovação financeira',d.listing_title,d.updated_at,false,true,'finance_deal',d.id
  from nucleo.commercial_deals d where d.organization_id=p_org and d.state='closed' and fin_level='manage' and not exists(select 1 from nucleo.finance_entries e where e.organization_id=p_org and e.deal_id=d.id and e.state='approved')
  union all
  select 'commission:'||a.id::text,'finance','Comissão aprovada','Sua comissão está disponível no Financeiro.',e.approved_at,false,false,'commission',a.id
  from nucleo.finance_allocations a join nucleo.finance_entries e on e.organization_id=a.organization_id and e.id=a.entry_id
  where a.organization_id=p_org and a.member_id=actor.id and e.state='approved' and e.approved_at>=recent_since
  union all
  select 'payment:'||x.id::text,'finance','Pagamento de comissão registrado','Um pagamento foi registrado em sua comissão.',x.created_at,false,false,'commission',a.id
  from nucleo.finance_movements x join nucleo.finance_allocations a on a.organization_id=x.organization_id and a.entry_id=x.entry_id and a.id=x.allocation_id
  join nucleo.finance_entries e on e.organization_id=a.organization_id and e.id=a.entry_id
  where x.organization_id=p_org and a.member_id=actor.id and x.kind='payment' and x.reversed_at is null and e.state='approved' and x.created_at>=recent_since
  union all
  select 'price:'||r.id::text||':'||r.state,'inventory',case r.state when 'pending' then 'Solicitação de preço' when 'approved' then 'Alteração de preço aprovada' else 'Solicitação de preço encerrada' end,
   l.reference_code||' · '||l.title,coalesce(r.decided_at,r.created_at),false,(r.state='pending'),'price',r.id
  from nucleo.listing_price_requests r join nucleo.listings l on l.organization_id=r.organization_id and l.id=r.listing_id
  where r.organization_id=p_org and nucleo.can_read_draft(l.id) and ((r.state='pending' and actor.role_key='owner') or (r.state<>'pending' and r.requester_membership_id=actor.id and r.decided_at>=recent_since))
  union all
  select 'portfolio:'||r.id::text||':'||r.state,'inventory',case when r.state='pending' then 'Alteração de imóvel aguardando decisão' when r.state='approved' then 'Alteração de imóvel aprovada' else 'Solicitação de imóvel encerrada' end,
   l.reference_code||' · '||l.title,coalesce(r.decided_at,r.created_at),false,(r.state='pending'),'property',l.id
  from nucleo.portfolio_change_requests r join nucleo.listings l on l.id=r.listing_id
  where l.organization_id=p_org and nucleo.can_read_draft(l.id) and ((r.state='pending' and actor.role_key='owner') or (r.state<>'pending' and r.requester_member_id=actor.id and r.decided_at>=recent_since))
  union all
  select 'release:'||r.id::text||':'||r.state,'inventory',case when r.state='pending_internal' then 'Publicação aguardando aprovação' when r.state='ready' then 'Publicação liberada' else 'Solicitação de publicação encerrada' end,
   l.reference_code||' · '||l.title,coalesce(r.decided_at,r.created_at),false,(r.state='pending_internal'),'property',l.id
  from nucleo.release_requests r join nucleo.listings l on l.organization_id=r.organization_id and l.id=r.listing_id
  where r.organization_id=p_org and nucleo.can_read_draft(l.id) and ((r.state='pending_internal' and actor.role_key='owner' and nucleo.release_is_current(r)) or (r.state<>'pending_internal' and r.requester_member_id=actor.id and r.decided_at>=recent_since))
 )
 select c.nkey,c.ncategory,c.ntitle,c.ndesc,c.ntime,c.nurgent,c.nactive,c.nkind,c.nid from candidates c;
end $$;

create function public.nucleo_notifications(p_org uuid,p_filter text,p_page int)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare actor nucleo.organization_memberships;
begin
 actor:=nucleo.notification_member(p_org);
 if actor.id is null then raise exception 'notifications unavailable' using errcode='42501';end if;
 if p_filter is null or p_filter not in ('all','unread','pending') or p_page is null or p_page not between 1 and 1000000 then raise exception 'invalid notification filters' using errcode='22023';end if;
 return (with available as (
  select c.*,r.read_at is not null as is_read from nucleo.notification_candidates(p_org) c
  left join nucleo.notification_reads r on r.organization_id=p_org and r.member_id=actor.id and r.notification_key=c.notification_key
 ), filtered as (
  select a.* from available a where p_filter='all' or (p_filter='unread' and not a.is_read) or (p_filter='pending' and a.active)
 ), pg as (select f.* from filtered f order by f.urgent desc,f.occurred_at desc,f.notification_key offset (p_page-1)*20 limit 20)
 select jsonb_build_object('unread',count(*) filter(where not a.is_read),'urgent',count(*) filter(where a.urgent and a.active),'pending',count(*) filter(where a.active),'total',(select count(*) from filtered),
 'items',(select coalesce(jsonb_agg(to_jsonb(pg) order by pg.urgent desc,pg.occurred_at desc,pg.notification_key),'[]'::jsonb) from pg)) from available a);
end $$;
create function public.nucleo_notification_read(p_org uuid,p_key text)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare actor nucleo.organization_memberships;
begin
 actor:=nucleo.notification_member(p_org);
 if actor.id is null then raise exception 'notifications unavailable' using errcode='42501';end if;
 if p_key is not null and (char_length(p_key) not between 1 and 160 or not exists(select 1 from nucleo.notification_candidates(p_org) c where c.notification_key=p_key)) then raise exception 'notification unavailable' using errcode='42501';end if;
 insert into nucleo.notification_reads(organization_id,member_id,notification_key)
 select p_org,actor.id,c.notification_key from nucleo.notification_candidates(p_org) c where p_key is null or c.notification_key=p_key
 on conflict(organization_id,member_id,notification_key) do nothing;
end $$;

-- Direct destinations enforce source permissions again (do not rely on inbox visibility).
create function public.nucleo_notification_lead(p_org uuid,p_lead uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare actor nucleo.organization_memberships; result jsonb;
begin
 actor:=nucleo.crm_member(p_org);
 if actor.id is null then raise exception 'CRM unavailable' using errcode='42501';end if;
 select to_jsonb(x) into result from (select l.id,l.name,l.contact,l.purpose,l.source,l.region,l.created_at,l.crm_stage as stage,l.first_contact_at,l.crm_revision as revision,l.crm_updated_at as updated_at,l.next_action_at,l.crm_note as note,
 coalesce(l.crm_responsible_member,l.assigned_member) as responsible_id,coalesce(pr.display_name,'') as responsible_name,t.name as team_name,p.reference_code,p.title as listing_title,l.listing_id,nucleo.crm_overdue(l) as overdue,
 coalesce(coalesce(l.crm_responsible_member,l.assigned_member)=actor.id,false) as can_edit,
 (coalesce(l.crm_responsible_member,l.assigned_member) is null and (actor.role_key in ('owner','administrator') or (actor.role_key='manager' and nucleo.crm_team_access(p_org,l.team_id)))) as can_claim
 from nucleo.flow_leads l left join nucleo.organization_memberships r on r.id=coalesce(l.crm_responsible_member,l.assigned_member) and r.organization_id=l.organization_id
 left join nucleo.profiles pr on pr.user_id=r.user_id left join nucleo.organization_teams t on t.id=l.team_id and t.organization_id=l.organization_id
 left join nucleo.listings p on p.id=l.listing_id and p.organization_id=l.organization_id
 where l.organization_id=p_org and l.id=p_lead and nucleo.crm_visible(l,actor)) x;
 if result is null then raise exception 'lead unavailable' using errcode='42501';end if;return result;
end $$;
create function public.nucleo_notification_price(p_org uuid,p_request uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare actor nucleo.organization_memberships; result jsonb;
begin
 actor:=nucleo.notification_member(p_org);
 if actor.id is null then raise exception 'notification unavailable' using errcode='42501';end if;
 select jsonb_build_object('id',r.id,'title',l.title,'old_price_cents',r.old_price_cents,'proposed_price_cents',r.proposed_price_cents,'reason',r.reason,'state',r.state,
 'can_approve',r.state='pending' and actor.role_key='owner' and r.requester_membership_id<>actor.id,'can_reject',r.state='pending' and actor.role_key='owner')
 into result from nucleo.listing_price_requests r join nucleo.listings l on l.organization_id=r.organization_id and l.id=r.listing_id
 where r.organization_id=p_org and r.id=p_request and nucleo.can_read_draft(l.id) and (actor.role_key='owner' or r.requester_membership_id=actor.id);
 if result is null then raise exception 'request unavailable' using errcode='42501';end if;return result;
end $$;
create function public.nucleo_notification_commission(p_org uuid,p_allocation uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare actor nucleo.organization_memberships; result jsonb;
begin
 actor:=nucleo.crm_member(p_org);
 if actor.id is null then raise exception 'finance unavailable' using errcode='42501';end if;
 select jsonb_build_object('id',a.id,'participant_role',a.participant_role,'amount_cents',a.amount_cents,'closed_on',e.closed_on,'purpose',e.purpose,'property_origin',e.property_origin,
 'property_title',case when nucleo.crm_visible(l,actor) then e.property_title else 'Negócio '||left(e.deal_id::text,8) end,'member_name',null,
 'paid',(select coalesce(sum(x.amount_cents),0) from nucleo.finance_movements x where x.organization_id=p_org and x.entry_id=e.id and x.allocation_id=a.id and x.kind='payment' and x.reversed_at is null))
 into result from nucleo.finance_allocations a join nucleo.finance_entries e on e.organization_id=a.organization_id and e.id=a.entry_id and e.state='approved'
 join nucleo.commercial_deals d on d.organization_id=e.organization_id and d.id=e.deal_id join nucleo.flow_leads l on l.organization_id=d.organization_id and l.id=d.lead_id
 where a.organization_id=p_org and a.id=p_allocation and a.member_id=actor.id;
 if result is null then raise exception 'commission unavailable' using errcode='42501';end if;return result;
end $$;
revoke all on function nucleo.notification_member(uuid),nucleo.notification_candidates(uuid) from public,anon,authenticated;
revoke all on function public.nucleo_notifications(uuid,text,int),public.nucleo_notification_read(uuid,text),public.nucleo_notification_lead(uuid,uuid),public.nucleo_notification_price(uuid,uuid),public.nucleo_notification_commission(uuid,uuid) from public,anon,authenticated;
grant execute on function public.nucleo_notifications(uuid,text,int),public.nucleo_notification_read(uuid,text),public.nucleo_notification_lead(uuid,uuid),public.nucleo_notification_price(uuid,uuid),public.nucleo_notification_commission(uuid,uuid) to authenticated;
-- Verification management is exclusive to the organization owner; publication checks are independent.
create or replace function public.nucleo_verification_status(p_org uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare v nucleo.professional_verifications%rowtype; owner_access boolean; kind text;
begin
 if not nucleo.is_org_owner(p_org) then raise exception 'organization unavailable' using errcode='42501';end if;
 owner_access:=nucleo.is_org_owner(p_org);
 select o.kind into kind from nucleo.organizations o where o.id=p_org;
 select * into v from nucleo.professional_verifications where organization_id=p_org order by case when state in ('pending','verified') then 0 else 1 end,created_at desc,id desc limit 1;
 return jsonb_build_object('kind',kind,'can_submit',owner_access and coalesce(v.state,'none') not in ('pending','verified'),'state',coalesce(v.state,'none'),
 'creci',case when owner_access then v.creci_number else null end,'uf',case when owner_access then v.uf else null end,'cnpj',case when owner_access then v.cnpj else null end);
end $$;
commit;
