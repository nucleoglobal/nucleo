begin;
-- A directory entry represents a verified organization (company or independent professional).
create function public.nucleo_directory(p_kind text,p_q text,p_page integer)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo as $$begin
 if p_kind is null or p_kind not in ('all','company','independent') or p_q is null or char_length(p_q)>160 or p_page is null or p_page not between 1 and 1000000 then raise exception 'invalid directory filters' using errcode='22023';end if;
 return (with eligible as (
  select o.id,o.public_name as name,o.kind,v.uf,v.creci_number
  from nucleo.organizations o join nucleo.professional_verifications v on v.organization_id=o.id and v.state='verified'
  where o.state='active' and (p_kind='all' or o.kind=p_kind) and (btrim(p_q)='' or position(nucleo.public_fold(btrim(p_q)) in nucleo.public_fold(o.public_name||' '||v.uf||' '||v.creci_number))>0
   or exists(select 1 from nucleo.public_eligible_offers e where e.advertiser_id=o.id and position(nucleo.public_fold(btrim(p_q)) in nucleo.public_fold(e.city||' '||e.neighborhood))>0))
 ), scores as (
  select e.id,e.name,e.kind,e.uf,e.creci_number,count(r.id) as count,round(avg(r.rating),1) as average,
   case when count(r.id)>0 then (sum(r.rating)+17.5)/(count(r.id)+5) end as rank
  from eligible e left join nucleo.reputation_reviews r on r.organization_id=e.id and r.member_id is null and r.state='published'
  group by e.id,e.name,e.kind,e.uf,e.creci_number
 ), paged as (select * from scores order by rank desc nulls last,count desc,name,id limit 24 offset ((p_page::bigint-1)*24))
 select jsonb_build_object('total',(select count(*) from eligible),'items',coalesce((select jsonb_agg(to_jsonb(p)||jsonb_build_object('properties',(select count(*) from nucleo.public_eligible_offers e where e.advertiser_id=p.id)) order by p.rank desc nulls last,p.count desc,p.name,p.id) from paged p),'[]'::jsonb)));
end$$;

create function public.nucleo_directory_portfolio(p_org uuid,p_page integer)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo as $$begin
 if p_page is null or p_page not between 1 and 1000000 then raise exception 'invalid page' using errcode='22023';end if;
 if not nucleo.reputation_org_public(p_org) then return null;end if;
 return (with offers as (
  select e.group_id as id,e.purpose,e.category,e.neighborhood,e.city,e.uf,e.bedrooms,e.parking,e.area_m2 as area,e.suites,e.price_cents,e.title,e.released_at,e.advertiser_id as matched_offer_id,1 as advertiser_count,e.listing_id
  from nucleo.public_eligible_offers e where e.advertiser_id=p_org
 ), paged as (select * from offers order by released_at desc,id,purpose limit 24 offset ((p_page::bigint-1)*24))
 select jsonb_build_object('total',(select count(*) from offers),'items',coalesce((select jsonb_agg((to_jsonb(p)-'listing_id')||jsonb_build_object('cover_photo',(select a.photo_id from nucleo.public_photo_assets a where a.listing_id=p.listing_id order by a.photo_rank,a.photo_id limit 1)) order by p.released_at desc,p.id,p.purpose) from paged p),'[]'::jsonb)));
end$$;

-- General contact has no property or customer-selected member. One open request per recipient/purpose.
create unique index directory_open_contact on nucleo.flow_leads(customer_user_id,organization_id,purpose) where source='Diretório' and crm_stage not in ('won','lost');
create function public.nucleo_directory_contact(p_org uuid,p_purpose text,p_contact text,p_accept_contact boolean)
returns uuid language plpgsql security definer set search_path=pg_catalog,nucleo as $$
declare customer uuid:=auth.uid(); customer_name text; recipient_kind text; recipient_member uuid; lead_id uuid;
begin
 if p_accept_contact is distinct from true or not nucleo.reputation_registered() or p_purpose is null or p_purpose not in ('sale','rent') or p_contact is null or char_length(btrim(p_contact)) not between 3 and 180 then raise exception 'verified contact required' using errcode='42501';end if;
 select p.display_name into customer_name from nucleo.profiles p where p.user_id=customer;
 if customer_name is null then raise exception 'profile required' using errcode='42501';end if;
 perform pg_advisory_xact_lock(hashtextextended(customer::text,758));
 perform nucleo.lock_flow_org(p_org);
 select o.kind into recipient_kind from nucleo.organizations o where o.id=p_org and nucleo.reputation_org_public(o.id);
 if recipient_kind is null then raise exception 'recipient unavailable' using errcode='42501';end if;
 if exists(select 1 from nucleo.organization_memberships m where m.organization_id=p_org and m.user_id=customer and m.state='active') then raise exception 'own organization' using errcode='42501';end if;
 select l.id into lead_id from nucleo.flow_leads l where l.organization_id=p_org and l.customer_user_id=customer and l.purpose=p_purpose and l.source='Diretório' and l.crm_stage not in ('won','lost');
 if lead_id is not null then return lead_id;end if;
 if (select count(*) from nucleo.flow_leads l where l.customer_user_id=customer and l.source='Diretório' and l.created_at>now()-interval '24 hours')>=10 then raise exception 'contact limit' using errcode='54000';end if;
 if recipient_kind='independent' then
  select m.id into recipient_member from nucleo.organization_memberships m where m.organization_id=p_org and m.state='active' and m.role_key='owner' order by m.created_at,m.id limit 1;
  if recipient_member is null then raise exception 'recipient unavailable' using errcode='42501';end if;
 else
  if not exists(select 1 from nucleo.organization_memberships m where m.organization_id=p_org and m.state='active' and m.role_key in ('owner','administrator')) then raise exception 'recipient unavailable' using errcode='42501';end if;
 end if;
 lead_id:=gen_random_uuid();
 insert into nucleo.flow_leads(id,organization_id,name,contact,purpose,source,region,category,created_by_member,assigned_member,revision,customer_user_id,crm_responsible_member)
 values(lead_id,p_org,customer_name,btrim(p_contact),p_purpose,'Diretório','','',null,recipient_member,0,customer,recipient_member);
 insert into nucleo.portal_contact_consents(lead_id,actor_id,organization_id,policy_version) values(lead_id,customer,p_org,'portal-contact-v1');
 return lead_id;
end$$;

-- Assign the general lead internally; never expose an assignment endpoint to customers.
create function public.nucleo_directory_assign(p_org uuid,p_lead uuid,p_revision bigint,p_member uuid)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo as $$
declare actor nucleo.organization_memberships; l nucleo.flow_leads; target nucleo.organization_memberships; dest_team uuid;
begin
 perform nucleo.lock_flow_org(p_org);
 actor:=nucleo.crm_member(p_org);
 select * into l from nucleo.flow_leads where organization_id=p_org and id=p_lead for update;
 select * into target from nucleo.organization_memberships where organization_id=p_org and id=p_member and state='active' and role_key in ('owner','administrator','manager','agent');
 if actor.id is null or actor.role_key not in ('owner','administrator') or target.id is null or l.id is null or l.source<>'Diretório' or l.crm_stage<>'new' or l.first_contact_at is not null or coalesce(l.crm_responsible_member,l.assigned_member) is not null or not exists(select 1 from nucleo.organizations where id=p_org and kind='company') then raise exception 'assignment unavailable' using errcode='42501';end if;
 if p_revision is distinct from l.crm_revision then raise exception 'stale lead' using errcode='22023';end if;
 if target.role_key='agent' then dest_team:=nucleo.flow_member_team(p_org,target.id);end if;
 update nucleo.flow_leads set crm_responsible_member=target.id,team_id=dest_team,crm_revision=crm_revision+1,crm_updated_at=clock_timestamp() where id=l.id;
 insert into nucleo.crm_events(lead_id,actor_id,event,before_stage,after_stage) values(l.id,auth.uid(),'directory_assigned',l.crm_stage,l.crm_stage);
end$$;

create function nucleo.directory_assignable(p_org uuid,p_lead uuid)
returns jsonb language sql stable security definer set search_path=pg_catalog,nucleo as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',m.id,'name',p.display_name) order by p.display_name,m.id),'[]'::jsonb)
 from nucleo.organization_memberships m join nucleo.profiles p on p.user_id=m.user_id
 where m.organization_id=p_org and m.state='active' and m.role_key in ('owner','administrator','manager','agent')
 and exists(select 1 from nucleo.organizations o where o.id=p_org and o.kind='company')
 and exists(select 1 from nucleo.organization_memberships a where a.organization_id=p_org and a.user_id=auth.uid() and a.state='active' and a.role_key in ('owner','administrator'))
 and exists(select 1 from nucleo.flow_leads l where l.id=p_lead and l.organization_id=p_org and l.source='Diretório' and l.crm_stage='new' and l.first_contact_at is null and coalesce(l.crm_responsible_member,l.assigned_member) is null);
$$;

create or replace function public.nucleo_crm_search(p_org uuid,p_view text default 'all',p_filter text default 'all',p_query text default '',p_member uuid default null,p_page int default 1)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare m nucleo.organization_memberships;
begin
 m:=nucleo.crm_member(p_org);
 if m.id is null then raise exception 'CRM unavailable' using errcode='42501';end if;
 if p_view is null or p_view not in ('all','mine','team') or p_filter is null or p_filter not in ('all','overdue','queue','direct','new','contacted','visit','proposal','won','lost','agenda') or p_page is null or p_page not between 1 and 1000000 or char_length(coalesce(p_query,''))>200 then raise exception 'invalid filters' using errcode='22023';end if;
 return (with visible as (
 select l.id,l.name,l.contact,l.purpose,l.source,l.region,l.created_at,l.crm_stage as stage,l.first_contact_at,l.crm_revision as revision,l.crm_updated_at as updated_at,l.next_action_at,l.crm_note as note,
 coalesce(l.crm_responsible_member,l.assigned_member) as responsible_id,coalesce(pr.display_name,'') as responsible_name,t.name as team_name,
 p.reference_code,p.title as listing_title,l.listing_id,nucleo.crm_overdue(l) as overdue,
 coalesce(coalesce(l.crm_responsible_member,l.assigned_member)=m.id,false) as can_edit,
 (coalesce(l.crm_responsible_member,l.assigned_member) is null and (m.role_key in ('owner','administrator') or (m.role_key='manager' and nucleo.crm_team_access(p_org,l.team_id)))) as can_claim
 from nucleo.flow_leads l left join nucleo.organization_memberships r on r.id=coalesce(l.crm_responsible_member,l.assigned_member) and r.organization_id=l.organization_id
 left join nucleo.profiles pr on pr.user_id=r.user_id
 left join nucleo.organization_teams t on t.id=l.team_id and t.organization_id=l.organization_id
 left join nucleo.listings p on p.id=l.listing_id and p.organization_id=l.organization_id
 where l.organization_id=p_org and nucleo.crm_visible(l,m)
 and (p_view='all' or (p_view='mine' and coalesce(l.crm_responsible_member,l.assigned_member)=m.id) or (p_view='team' and m.role_key in ('manager','owner','administrator') and l.team_id is not null and nucleo.crm_team_access(p_org,l.team_id)))
 ), filtered as (
 select * from visible where (p_member is null or responsible_id=p_member)
 and (p_filter='all' or (p_filter='direct' and source='Diretório') or (p_filter='overdue' and overdue) or (p_filter='queue' and responsible_id is null and stage='new') or (p_filter='agenda' and next_action_at is not null and stage not in ('won','lost')) or stage=p_filter)
 and (btrim(coalesce(p_query,''))='' or position(nucleo.public_fold(btrim(p_query)) in nucleo.public_fold(name||' '||contact||' '||coalesce(reference_code,'')||' '||coalesce(listing_title,'')))>0)
 ), page as (select * from filtered order by overdue desc,case when overdue then created_at end asc,case when p_filter='agenda' then next_action_at end asc,created_at desc,id offset (p_page-1)*30 limit 30)
 select jsonb_build_object('observed_at',statement_timestamp(),'total',(select count(*) from filtered),
 'items',(select coalesce(jsonb_agg(to_jsonb(page)||jsonb_build_object('assignable',nucleo.directory_assignable(p_org,page.id)) order by overdue desc,case when overdue then created_at end asc,case when p_filter='agenda' then next_action_at end asc,created_at desc,id),'[]'::jsonb) from page),
 'counts',jsonb_build_object('all',(select count(*) from visible),'new',(select count(*) from visible where stage='new'),'overdue',(select count(*) from visible where overdue),'direct',(select count(*) from visible where source='Diretório'),'queue',(select count(*) from visible where responsible_id is null and stage='new'),'contacted',(select count(*) from visible where stage='contacted'),'visit',(select count(*) from visible where stage='visit'),'proposal',(select count(*) from visible where stage='proposal'),'won',(select count(*) from visible where stage='won'),'lost',(select count(*) from visible where stage='lost'),'agenda',(select count(*) from visible where next_action_at is not null and stage not in ('won','lost'))),
 'members',(select coalesce(jsonb_agg(to_jsonb(x) order by x.name,x.id),'[]'::jsonb) from (select distinct responsible_id as id,responsible_name as name from visible where responsible_id is not null) x)));
end $$;

create or replace function nucleo.notification_candidates(p_org uuid)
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
  select l.id,l.name,l.source,l.created_at,l.first_contact_at,l.crm_stage,l.crm_updated_at,l.next_action_at,l.team_id,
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
  select 'directory-new:'||l.id::text,'crm','Novo contato da imobiliária',l.name||' · aguardando distribuição',l.created_at,false,true,'lead',l.id
  from visible_leads l where l.source='Diretório' and l.responsible_id is null and l.crm_stage='new' and actor.role_key in ('owner','administrator')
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
  union all
  select 'profile-name:'||r.id::text,'profile','Solicitação de alteração de nome',r.old_name||' → '||r.new_name,r.created_at,false,true,'profile_review',r.id
  from nucleo.profile_name_requests r cross join lateral nucleo.profile_name_scopes(r.user_id) s
  where r.state='pending' and s.org_id=p_org and s.manager_id=actor.id
   and not exists(select 1 from nucleo.profile_name_reviews v where v.request_id=r.id and v.agent_id=s.agent_id and v.manager_id=actor.id)
  union all
  select 'profile-result:'||r.id::text||':'||r.state,'profile',case when r.state='approved' then 'Alteração de nome aprovada' else 'Alteração de nome recusada' end,
   r.new_name,r.decided_at,false,false,'profile_account',r.id
  from nucleo.profile_name_requests r where r.user_id=actor.user_id and r.requires_review and r.state in ('approved','rejected') and r.decided_at>=recent_since
   and exists(select 1 from nucleo.profile_name_reviews v where v.request_id=r.id and v.organization_id=p_org)
 )
 select c.nkey,c.ncategory,c.ntitle,c.ndesc,c.ntime,c.nurgent,c.nactive,c.nkind,c.nid from candidates c;
end $$;

create or replace function public.nucleo_notification_lead(p_org uuid,p_lead uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare actor nucleo.organization_memberships; result jsonb;
begin
 actor:=nucleo.crm_member(p_org);
 if actor.id is null then raise exception 'CRM unavailable' using errcode='42501';end if;
 select to_jsonb(x)||jsonb_build_object('assignable',nucleo.directory_assignable(p_org,p_lead)) into result from (select l.id,l.name,l.contact,l.purpose,l.source,l.region,l.created_at,l.crm_stage as stage,l.first_contact_at,l.crm_revision as revision,l.crm_updated_at as updated_at,l.next_action_at,l.crm_note as note,
 coalesce(l.crm_responsible_member,l.assigned_member) as responsible_id,coalesce(pr.display_name,'') as responsible_name,t.name as team_name,p.reference_code,p.title as listing_title,l.listing_id,nucleo.crm_overdue(l) as overdue,
 coalesce(coalesce(l.crm_responsible_member,l.assigned_member)=actor.id,false) as can_edit,
 (coalesce(l.crm_responsible_member,l.assigned_member) is null and (actor.role_key in ('owner','administrator') or (actor.role_key='manager' and nucleo.crm_team_access(p_org,l.team_id)))) as can_claim
 from nucleo.flow_leads l left join nucleo.organization_memberships r on r.id=coalesce(l.crm_responsible_member,l.assigned_member) and r.organization_id=l.organization_id
 left join nucleo.profiles pr on pr.user_id=r.user_id left join nucleo.organization_teams t on t.id=l.team_id and t.organization_id=l.organization_id
 left join nucleo.listings p on p.id=l.listing_id and p.organization_id=l.organization_id
 where l.organization_id=p_org and l.id=p_lead and nucleo.crm_visible(l,actor)) x;
 if result is null then raise exception 'lead unavailable' using errcode='42501';end if;return result;
end $$;

create or replace function nucleo.reputation_eligible(p_lead uuid,p_member uuid) returns boolean
language sql stable security definer set search_path=pg_catalog,nucleo as $$
 select nucleo.reputation_registered() and exists(
 select 1 from nucleo.flow_leads l
 where l.id=p_lead and l.customer_user_id=auth.uid() and ((l.source='Portal' and l.listing_id is not null) or (l.source='Diretório' and p_member is null and exists(select 1 from nucleo.portal_contact_consents c where c.lead_id=l.id and c.actor_id=auth.uid() and c.organization_id=l.organization_id)))
 and nucleo.reputation_org_public(l.organization_id)
 and not exists(select 1 from nucleo.organization_memberships m where m.organization_id=l.organization_id and m.user_id=auth.uid())
 and ((p_member is null and (l.first_contact_at is not null or l.created_at<=now()-interval '24 hours'))
 or (p_member is not null and l.first_contact_at is not null and exists(
 select 1 from nucleo.crm_events e join nucleo.organization_memberships m on m.user_id=e.actor_id and m.organization_id=l.organization_id
 where e.lead_id=l.id and e.event='first_contact' and m.id=p_member and m.state='active' and m.user_id<>auth.uid()))));
$$;

revoke all on function public.nucleo_directory(text,text,integer),public.nucleo_directory_portfolio(uuid,integer),public.nucleo_directory_contact(uuid,text,text,boolean),public.nucleo_directory_assign(uuid,uuid,bigint,uuid),nucleo.directory_assignable(uuid,uuid) from public,anon,authenticated;
grant execute on function public.nucleo_directory(text,text,integer),public.nucleo_directory_portfolio(uuid,integer) to anon,authenticated;
grant execute on function public.nucleo_directory_contact(uuid,text,text,boolean),public.nucleo_directory_assign(uuid,uuid,bigint,uuid) to authenticated;
commit;
