begin;
-- Only an active assigned manager has approval authority. Unmanaged profiles can edit freely.
create function nucleo.profile_name_scopes(p_user uuid)
returns table(org_id uuid,agent_id uuid,manager_id uuid)
language sql stable security definer set search_path=pg_catalog,nucleo
as $$
 select m.organization_id,m.id,g.id
 from nucleo.organization_memberships m
 join nucleo.organizations o on o.id=m.organization_id and o.state in ('active','pending')
 join nucleo.organization_team_members x on x.organization_id=m.organization_id and x.member_id=m.id
 join nucleo.organization_teams t on t.organization_id=x.organization_id and t.id=x.team_id
 join nucleo.organization_memberships g on g.organization_id=t.organization_id and g.id=t.manager_member_id and g.state='active' and g.role_key='manager'
 where m.user_id=p_user and m.state='active' and m.role_key='agent' and g.user_id<>p_user;
$$;
create function nucleo.profile_name_requires_review()
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select exists(select 1 from nucleo.profile_name_scopes(auth.uid())); $$;
revoke all on function nucleo.profile_name_scopes(uuid),nucleo.profile_name_requires_review() from public,anon,authenticated;
grant execute on function nucleo.profile_name_requires_review() to authenticated;
-- Prevent raw profile writes from bypassing approvals; preserve free self-edit for unmanaged profiles.
drop policy profiles_update_self on nucleo.profiles;
create policy profiles_update_self on nucleo.profiles for update to authenticated
 using(user_id=(select auth.uid()) and not nucleo.profile_name_requires_review())
 with check(user_id=(select auth.uid()) and not nucleo.profile_name_requires_review());

create table nucleo.profile_name_requests(
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references nucleo.profiles(user_id) on delete cascade,
 old_name text not null,
 new_name text not null check(char_length(btrim(new_name)) between 2 and 120 and new_name !~ '[[:cntrl:]]'),
 state text not null check(state in ('pending','approved','rejected','cancelled')),
 created_at timestamptz not null default clock_timestamp(),
 decided_at timestamptz,
 requires_review boolean not null
);
create unique index profile_name_one_pending on nucleo.profile_name_requests(user_id) where state='pending';
create index profile_name_history on nucleo.profile_name_requests(user_id,created_at desc);
create table nucleo.profile_name_reviews(
 request_id uuid not null references nucleo.profile_name_requests(id) on delete cascade,
 organization_id uuid not null,
 agent_id uuid not null,
 manager_id uuid not null,
 approved boolean not null,
 decided_at timestamptz not null default clock_timestamp(),
 primary key(request_id,agent_id,manager_id),
 foreign key(organization_id,agent_id) references nucleo.organization_memberships(organization_id,id),
 foreign key(organization_id,manager_id) references nucleo.organization_memberships(organization_id,id)
);
alter table nucleo.profile_name_requests enable row level security;
alter table nucleo.profile_name_reviews enable row level security;
revoke all on nucleo.profile_name_requests,nucleo.profile_name_reviews from public,anon,authenticated;

create function public.nucleo_profile_name_status()
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare result jsonb;
begin
 if auth.uid() is null then raise exception 'profile unavailable' using errcode='42501';end if;
 select jsonb_build_object('name',p.display_name,'requires_review',nucleo.profile_name_requires_review(),
 'request',(select jsonb_build_object('id',r.id,'name',r.new_name,'state',r.state,'created_at',r.created_at)
 from nucleo.profile_name_requests r where r.user_id=p.user_id order by r.created_at desc,r.id desc limit 1),
 'has_photo',exists(select 1 from storage.objects s where s.bucket_id='nucleo-profile-photos' and s.name=p.user_id::text||'/avatar.webp'))
 into result from nucleo.profiles p where p.user_id=auth.uid();
 if result is null then raise exception 'profile unavailable' using errcode='42501';end if;return result;
end $$;

create function public.nucleo_profile_name_request(p_name text)
returns text language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare current_name text; cleaned text:=btrim(p_name); needs_review boolean;
begin
 if cleaned is null or char_length(cleaned) not between 2 and 120 or cleaned ~ '[[:cntrl:]]' then raise exception 'invalid name' using errcode='22023';end if;
 select p.display_name into current_name from nucleo.profiles p where p.user_id=auth.uid() for update;
 if not found then raise exception 'profile unavailable' using errcode='42501';end if;
 if cleaned=current_name then raise exception 'name unchanged' using errcode='22023';end if;
 needs_review:=nucleo.profile_name_requires_review();
 update nucleo.profile_name_requests r set state='cancelled',decided_at=clock_timestamp() where r.user_id=auth.uid() and r.state='pending';
 insert into nucleo.profile_name_requests(user_id,old_name,new_name,state,requires_review,decided_at)
 values(auth.uid(),current_name,cleaned,case when needs_review then 'pending' else 'approved' end,needs_review,case when not needs_review then clock_timestamp() end);
 if not needs_review then update nucleo.profiles set display_name=cleaned where user_id=auth.uid();end if;
 return case when needs_review then 'pending' else 'approved' end;
end $$;

create function public.nucleo_profile_name_cancel(p_request uuid)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
begin
 perform 1 from nucleo.profiles p where p.user_id=auth.uid() for update;
 update nucleo.profile_name_requests r set state='cancelled',decided_at=clock_timestamp() where r.id=p_request and r.user_id=auth.uid() and r.state='pending';
 if not found then raise exception 'request unavailable' using errcode='42501';end if;
end $$;

create function public.nucleo_profile_name_review(p_org uuid,p_request uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare actor nucleo.organization_memberships; result jsonb;
begin
 actor:=nucleo.notification_member(p_org);
 if actor.id is null or actor.role_key<>'manager' then raise exception 'request unavailable' using errcode='42501';end if;
 select jsonb_build_object('id',r.id,'current_name',p.display_name,'new_name',r.new_name,'state',r.state,'created_at',r.created_at,
 'can_decide',r.state='pending' and not exists(select 1 from nucleo.profile_name_reviews v where v.request_id=r.id and v.agent_id=s.agent_id and v.manager_id=actor.id))
 into result from nucleo.profile_name_requests r join nucleo.profiles p on p.user_id=r.user_id
 cross join lateral nucleo.profile_name_scopes(r.user_id) s
 where r.id=p_request and s.org_id=p_org and s.manager_id=actor.id;
 if result is null then raise exception 'request unavailable' using errcode='42501';end if;return result;
end $$;

create function public.nucleo_profile_name_decide(p_org uuid,p_request uuid,p_approve boolean)
returns text language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare actor nucleo.organization_memberships; subject uuid; agent uuid; req nucleo.profile_name_requests; current_name text;
begin
 if p_approve is null then raise exception 'invalid decision' using errcode='22023';end if;
 actor:=nucleo.notification_member(p_org);
 if actor.id is null or actor.role_key<>'manager' then raise exception 'request unavailable' using errcode='42501';end if;
 select r.user_id into subject from nucleo.profile_name_requests r where r.id=p_request;
 if subject is null or not exists(select 1 from nucleo.profile_name_scopes(subject) s where s.org_id=p_org and s.manager_id=actor.id) then raise exception 'request unavailable' using errcode='42501';end if;
 -- Lock profile before request, matching the requester operations.
 select p.display_name into current_name from nucleo.profiles p where p.user_id=subject for update;
 select r.* into req from nucleo.profile_name_requests r where r.id=p_request for update;
 select s.agent_id into agent from nucleo.profile_name_scopes(subject) s where s.org_id=p_org and s.manager_id=actor.id;
 if agent is null or req.state<>'pending' or req.old_name<>current_name or exists(select 1 from nucleo.profile_name_reviews v where v.request_id=req.id and v.agent_id=agent and v.manager_id=actor.id) then raise exception 'request unavailable' using errcode='42501';end if;
 insert into nucleo.profile_name_reviews(request_id,organization_id,agent_id,manager_id,approved) values(req.id,p_org,agent,actor.id,p_approve);
 if not p_approve then
  update nucleo.profile_name_requests set state='rejected',decided_at=clock_timestamp() where id=req.id;return 'rejected';
 end if;
 -- A global name cannot bypass another currently assigned manager.
 if exists(select 1 from nucleo.profile_name_scopes(subject) s where not exists(select 1 from nucleo.profile_name_reviews v where v.request_id=req.id and v.agent_id=s.agent_id and v.manager_id=s.manager_id and v.approved)) then return 'pending';end if;
 update nucleo.profiles set display_name=req.new_name where user_id=subject;
 update nucleo.profile_name_requests set state='approved',decided_at=clock_timestamp() where id=req.id;
 return 'approved';
end $$;

-- One private, replaceable image per user. No arbitrary user or path accepted by the application.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('nucleo-profile-photos','nucleo-profile-photos',false,1048576,array['image/webp']);
create policy nucleo_profile_photo_read on storage.objects for select to authenticated using(bucket_id='nucleo-profile-photos' and name=(select auth.uid())::text||'/avatar.webp');
create policy nucleo_profile_photo_insert on storage.objects for insert to authenticated with check(bucket_id='nucleo-profile-photos' and name=(select auth.uid())::text||'/avatar.webp');
create policy nucleo_profile_photo_update on storage.objects for update to authenticated using(bucket_id='nucleo-profile-photos' and name=(select auth.uid())::text||'/avatar.webp') with check(bucket_id='nucleo-profile-photos' and name=(select auth.uid())::text||'/avatar.webp');
create policy nucleo_profile_photo_delete on storage.objects for delete to authenticated using(bucket_id='nucleo-profile-photos' and name=(select auth.uid())::text||'/avatar.webp');

revoke all on function public.nucleo_profile_name_status(),public.nucleo_profile_name_request(text),public.nucleo_profile_name_cancel(uuid),public.nucleo_profile_name_review(uuid,uuid),public.nucleo_profile_name_decide(uuid,uuid,boolean) from public,anon,authenticated;
grant execute on function public.nucleo_profile_name_status(),public.nucleo_profile_name_request(text),public.nucleo_profile_name_cancel(uuid),public.nucleo_profile_name_review(uuid,uuid),public.nucleo_profile_name_decide(uuid,uuid,boolean) to authenticated;

create or replace function public.nucleo_complete_registration(p_name text, p_kind text, p_org_name text default null)
returns jsonb language plpgsql security definer
set search_path = pg_catalog, nucleo
as $$
declare
  subject uuid := auth.uid();
  org uuid;
begin
  if subject is null then raise exception 'authentication required' using errcode = '28000'; end if;
  if p_kind is null or p_kind not in ('consumer','independent','company')
      or p_name is null or char_length(btrim(p_name)) not between 2 and 120
      or (p_kind = 'company' and (p_org_name is null or char_length(btrim(p_org_name)) not between 2 and 160))
  then raise exception 'invalid registration' using errcode = '22023'; end if;
  -- Serialize retries/concurrent requests for this subject only.
  perform pg_advisory_xact_lock(hashtextextended(subject::text, 741));
  if exists (select 1 from nucleo.account_registrations where user_id = subject) then
    return public.nucleo_my_registration();
  end if;
  insert into nucleo.profiles(user_id, display_name) values (subject, btrim(p_name))
  on conflict (user_id) do nothing;
  if p_kind <> 'consumer' then
    org := nucleo.create_organization(case when p_kind = 'company' then btrim(p_org_name) else btrim(p_name) end, p_kind);
  end if;
  insert into nucleo.account_registrations(user_id, account_kind, initial_org_id) values (subject, p_kind, org);
  return public.nucleo_my_registration();
end;
$$;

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


commit;
