-- CRM operates on the same Flow lead IDs. No duplicated customer queues.
begin;
-- Managers may operate their own portfolio by default, like agents.
-- Explicit individual and role overrides retain precedence.
update nucleo.role_template_permissions set scope='own' where role_key='manager' and action_key='listing.create' and scope='team';
update nucleo.role_template_permissions set scope='assigned' where role_key='manager' and action_key='listing.edit_content' and scope='team';
alter table nucleo.flow_leads
 alter column created_by_member drop not null,
 add column customer_user_id uuid references auth.users(id),
 add column listing_id uuid,
 add constraint crm_listing_fk foreign key(organization_id,listing_id) references nucleo.listings(organization_id,id),
 add column crm_responsible_member uuid,
 add column crm_stage text not null default 'new' check(crm_stage in ('new','contacted','visit','proposal','won','lost')),
 add column first_contact_at timestamptz,
 add column crm_revision bigint not null default 0,
 add column crm_updated_at timestamptz,
 add column next_action_at timestamptz,
 add column crm_note text not null default '' check(char_length(crm_note)<=2000),
 add constraint crm_responsible_fk foreign key(organization_id,crm_responsible_member) references nucleo.organization_memberships(organization_id,id),
 add constraint crm_lead_origin check(created_by_member is not null or customer_user_id is not null);
create unique index crm_portal_customer_listing on nucleo.flow_leads(customer_user_id,listing_id) where customer_user_id is not null;
create index crm_portal_customer_recent on nucleo.flow_leads(customer_user_id,created_at desc) where customer_user_id is not null;
create index crm_lead_sla on nucleo.flow_leads(organization_id,created_at) where first_contact_at is null and crm_stage='new';
create index crm_owner_recent on nucleo.flow_leads(organization_id,(coalesce(crm_responsible_member,assigned_member)),created_at desc);
create table nucleo.crm_events(
 id uuid primary key default gen_random_uuid(),
 lead_id uuid not null references nucleo.flow_leads(id),
 actor_id uuid not null references auth.users(id),
 event text not null,
 before_stage text,
 after_stage text,
 occurred_at timestamptz not null default clock_timestamp()
);
alter table nucleo.crm_events enable row level security;
revoke all on nucleo.crm_events from public,anon,authenticated;

-- Scopes are determined by the authenticated membership, not browser filters.
create function nucleo.crm_member(p_org uuid)
returns nucleo.organization_memberships language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select m from nucleo.organization_memberships m where m.organization_id=p_org and m.user_id=auth.uid() and m.state='active' and m.role_key in ('owner','administrator','manager','agent') and nucleo.is_active_member(p_org); $$;
create function nucleo.crm_team_access(p_org uuid,p_team uuid)
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select p_team is not null and nucleo.flow_scope_allowed(p_org,p_team); $$;
create function nucleo.crm_visible(l nucleo.flow_leads,m nucleo.organization_memberships)
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select coalesce(m.organization_id=l.organization_id and (m.role_key in ('owner','administrator') or coalesce(l.crm_responsible_member,l.assigned_member)=m.id or (m.role_key='manager' and nucleo.crm_team_access(l.organization_id,l.team_id))),false); $$;
create function nucleo.crm_overdue(l nucleo.flow_leads)
returns boolean language sql stable set search_path=pg_catalog
as $$ select l.first_contact_at is null and l.crm_stage='new' and l.created_at<=statement_timestamp()-interval '15 minutes'; $$;

create function public.nucleo_crm_alerts(p_org uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare m nucleo.organization_memberships;
begin
 m:=nucleo.crm_member(p_org);
 if m.id is null then raise exception 'CRM unavailable' using errcode='42501';end if;
 return (select jsonb_build_object('overdue',count(*),'oldest',min(l.created_at))
 from nucleo.flow_leads l where l.organization_id=p_org and l.first_contact_at is null and l.crm_stage='new' and l.created_at<=statement_timestamp()-interval '15 minutes' and nucleo.crm_visible(l,m));
end $$;

create function public.nucleo_crm_search(p_org uuid,p_view text default 'all',p_filter text default 'all',p_query text default '',p_member uuid default null,p_page int default 1)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare m nucleo.organization_memberships;
begin
 m:=nucleo.crm_member(p_org);
 if m.id is null then raise exception 'CRM unavailable' using errcode='42501';end if;
 if p_view is null or p_view not in ('all','mine','team') or p_filter is null or p_filter not in ('all','overdue','queue','new','contacted','visit','proposal','won','lost','agenda') or p_page is null or p_page not between 1 and 1000000 or char_length(coalesce(p_query,''))>200 then raise exception 'invalid filters' using errcode='22023';end if;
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
 and (p_filter='all' or (p_filter='overdue' and overdue) or (p_filter='queue' and responsible_id is null and stage='new') or (p_filter='agenda' and next_action_at is not null and stage not in ('won','lost')) or stage=p_filter)
 and (btrim(coalesce(p_query,''))='' or position(nucleo.public_fold(btrim(p_query)) in nucleo.public_fold(name||' '||contact||' '||coalesce(reference_code,'')||' '||coalesce(listing_title,'')))>0)
 ), page as (select * from filtered order by overdue desc,case when overdue then created_at end asc,case when p_filter='agenda' then next_action_at end asc,created_at desc,id offset (p_page-1)*30 limit 30)
 select jsonb_build_object('observed_at',statement_timestamp(),'total',(select count(*) from filtered),
 'items',(select coalesce(jsonb_agg(to_jsonb(page) order by overdue desc,case when overdue then created_at end asc,case when p_filter='agenda' then next_action_at end asc,created_at desc,id),'[]'::jsonb) from page),
 'counts',jsonb_build_object('all',(select count(*) from visible),'new',(select count(*) from visible where stage='new'),'overdue',(select count(*) from visible where overdue),'queue',(select count(*) from visible where responsible_id is null and stage='new'),'contacted',(select count(*) from visible where stage='contacted'),'visit',(select count(*) from visible where stage='visit'),'proposal',(select count(*) from visible where stage='proposal'),'won',(select count(*) from visible where stage='won'),'lost',(select count(*) from visible where stage='lost'),'agenda',(select count(*) from visible where next_action_at is not null and stage not in ('won','lost'))),
 'members',(select coalesce(jsonb_agg(to_jsonb(x) order by x.name,x.id),'[]'::jsonb) from (select distinct responsible_id as id,responsible_name as name from visible where responsible_id is not null) x)));
end $$;

-- Personal prospecting stays with the professional, without consuming a rotation slot.
create function public.nucleo_crm_create_own(p_org uuid,p_id uuid,p_name text,p_contact text,p_purpose text,p_reference text default '')
returns uuid language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare m nucleo.organization_memberships; p nucleo.listings; t uuid;
begin
 m:=nucleo.crm_member(p_org);
 if m.id is null then raise exception 'CRM unavailable' using errcode='42501';end if;
 if p_id is null or p_name is null or p_contact is null or char_length(btrim(p_contact)) not between 3 and 180 or p_reference is null or char_length(p_reference)>30 then raise exception 'invalid lead' using errcode='22023';end if;
 perform nucleo.lock_flow_org(p_org);m:=nucleo.crm_member(p_org);
 if m.id is null then raise exception 'CRM unavailable' using errcode='42501';end if;
 if exists(select 1 from nucleo.flow_leads where id=p_id and organization_id=p_org and created_by_member=m.id and source='Cadastro próprio') then return p_id;end if;
 if btrim(p_reference)<>'' then
  select l.* into p from nucleo.listings l where l.organization_id=p_org and replace(l.reference_code,'-','')=regexp_replace(upper(btrim(p_reference)),'[[:space:]-]','','g')
   and (nucleo.can_read_draft(l.id) or exists(select 1 from nucleo.public_eligible_offers e where e.listing_id=l.id));
  if p.id is null then raise exception 'property unavailable' using errcode='42501';end if;
 end if;
 t:=nucleo.flow_member_team(p_org,m.id);
 -- A manager's personal clients are not assigned arbitrarily to one of several teams.
 insert into nucleo.flow_leads(id,organization_id,name,contact,purpose,source,region,category,created_by_member,assigned_member,revision,team_id,listing_id)
 values(p_id,p_org,btrim(p_name),btrim(p_contact),coalesce(p.purpose,p_purpose),'Cadastro próprio','',coalesce((select category from nucleo.canonical_properties where id=p.property_id),''),m.id,m.id,0,t,p.id);
 insert into nucleo.crm_events(lead_id,actor_id,event,after_stage) values(p_id,auth.uid(),'created','new');
 return p_id;
end $$;

-- Claim a visible unassigned lead. Preserve original Flow routing history.
create function public.nucleo_crm_claim(p_org uuid,p_lead uuid,p_revision bigint)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare m nucleo.organization_memberships; l nucleo.flow_leads;
begin
 m:=nucleo.crm_member(p_org);
 if m.id is null then raise exception 'CRM unavailable' using errcode='42501';end if;
 perform nucleo.lock_flow_org(p_org);
 m:=nucleo.crm_member(p_org);
 select * into l from nucleo.flow_leads where organization_id=p_org and id=p_lead for update;
 if m.id is null or l.id is null or not nucleo.crm_visible(l,m) or m.role_key not in ('owner','administrator','manager') or coalesce(l.crm_responsible_member,l.assigned_member) is not null then raise exception 'lead unavailable' using errcode='42501';end if;
 if p_revision is distinct from l.crm_revision then raise exception 'stale lead' using errcode='22023';end if;
 update nucleo.flow_leads set crm_responsible_member=m.id,crm_revision=crm_revision+1,crm_updated_at=clock_timestamp() where id=l.id;
 insert into nucleo.crm_events(lead_id,actor_id,event,before_stage,after_stage) values(l.id,auth.uid(),'claimed',l.crm_stage,l.crm_stage);
end $$;

create function public.nucleo_crm_update(p_org uuid,p_lead uuid,p_revision bigint,p_stage text,p_note text,p_next timestamptz,p_contacted boolean)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare m nucleo.organization_memberships; l nucleo.flow_leads;
begin
 m:=nucleo.crm_member(p_org);
 if m.id is null then raise exception 'CRM unavailable' using errcode='42501';end if;
 perform nucleo.lock_flow_org(p_org);m:=nucleo.crm_member(p_org);
 select * into l from nucleo.flow_leads where organization_id=p_org and id=p_lead for update;
 if m.id is null or l.id is null or coalesce(l.crm_responsible_member,l.assigned_member) is distinct from m.id then raise exception 'lead unavailable' using errcode='42501';end if;
 if l.crm_revision is distinct from p_revision or p_stage is null or p_stage not in ('new','contacted','visit','proposal','won','lost') or p_note is null or char_length(p_note)>2000 or p_contacted is null then raise exception 'invalid update' using errcode='22023';end if;
 if l.first_contact_at is null and not p_contacted and p_stage='lost' and char_length(btrim(p_note))<3 then raise exception 'record closure reason' using errcode='22023';end if;
 if l.first_contact_at is null and not p_contacted and p_stage not in ('new','lost') then raise exception 'record first contact' using errcode='22023';end if;
 if p_contacted and p_stage='new' then p_stage:='contacted';end if;
 if l.first_contact_at is not null and p_stage='new' then raise exception 'cannot erase first contact' using errcode='22023';end if;
 update nucleo.flow_leads set crm_stage=p_stage,crm_note=p_note,next_action_at=p_next,crm_revision=crm_revision+1,crm_updated_at=clock_timestamp(),first_contact_at=case when p_contacted then coalesce(l.first_contact_at,clock_timestamp()) else l.first_contact_at end where id=l.id;
 insert into nucleo.crm_events(lead_id,actor_id,event,before_stage,after_stage) values(l.id,auth.uid(),case when p_contacted and l.first_contact_at is null then 'first_contact' else 'updated' end,l.crm_stage,p_stage);
end $$;
revoke all on function nucleo.crm_member(uuid),nucleo.crm_team_access(uuid,uuid),nucleo.crm_visible(nucleo.flow_leads,nucleo.organization_memberships),nucleo.crm_overdue(nucleo.flow_leads),public.nucleo_crm_alerts(uuid),public.nucleo_crm_search(uuid,text,text,text,uuid,int),public.nucleo_crm_create_own(uuid,uuid,text,text,text,text),public.nucleo_crm_claim(uuid,uuid,bigint),public.nucleo_crm_update(uuid,uuid,bigint,text,text,timestamptz,boolean) from public,anon,authenticated;
grant execute on function public.nucleo_crm_alerts(uuid),public.nucleo_crm_search(uuid,text,text,text,uuid,int),public.nucleo_crm_create_own(uuid,uuid,text,text,text,text),public.nucleo_crm_claim(uuid,uuid,bigint),public.nucleo_crm_update(uuid,uuid,bigint,text,text,timestamptz,boolean) to authenticated;

-- Portal contact is explicitly submitted by a confirmed consumer/professional.
-- The listing's responsible member is the origin for an 'own' Flow rule, not
-- the authenticated customer. No staff credentials or client-selected assignee.
create function public.nucleo_crm_portal_interest(p_group uuid,p_org uuid,p_purpose text,p_contact text)
returns uuid language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare subject uuid:=auth.uid(); customer_name text; offer record; listing uuid; creator uuid; assigned uuid; dest_team uuid; global_target uuid; rev bigint:=0; team_rev bigint; rr jsonb; idx integer; team_idx integer; selected_rule jsonb; n bigint; minute_of_day integer; p_team uuid:=null; p_source text:='Portal'; p_region text; p_category text; result_id uuid;
begin
 if subject is null or not exists(select 1 from auth.users u where u.id=subject and u.email_confirmed_at is not null) or p_contact is null or char_length(btrim(p_contact)) not between 3 and 180 then raise exception 'verified contact required' using errcode='42501';end if;
 select display_name into customer_name from nucleo.profiles where user_id=subject;
 if customer_name is null then raise exception 'complete profile' using errcode='42501';end if;
 perform pg_advisory_xact_lock(hashtextextended(subject::text,758));
 select * into offer from nucleo.public_eligible_offers where group_id=p_group and advertiser_id=p_org and purpose=p_purpose;
 if not found then raise exception 'offer unavailable' using errcode='42501';end if;
 perform nucleo.lock_flow_org(p_org);
 select * into offer from nucleo.public_eligible_offers where group_id=p_group and advertiser_id=p_org and purpose=p_purpose;
 if not found then raise exception 'offer unavailable' using errcode='42501';end if;
 listing:=offer.listing_id;p_region:=coalesce(offer.neighborhood,'');p_category:=offer.category;
 select id into result_id from nucleo.flow_leads where customer_user_id=subject and listing_id=listing;
 if result_id is not null then return result_id;end if;
 if (select count(*) from nucleo.flow_leads where customer_user_id=subject and created_at>clock_timestamp()-interval '10 minutes')>=10 then raise exception 'contact rate exceeded' using errcode='22023';end if;
 select assigned_membership_id into creator from nucleo.listings where id=listing and organization_id=p_org;
 minute_of_day:=extract(hour from timezone('America/Sao_Paulo',now()))::int*60+extract(minute from timezone('America/Sao_Paulo',now()))::int;
 if p_team is null then
  select revision into rev from nucleo.flow_workspaces where organization_id=p_org;
  select rules into rr from nucleo.flow_versions where organization_id=p_org and revision=rev;
  select value,ordinality::int into selected_rule,idx from jsonb_array_elements(coalesce(rr,'[]'::jsonb)) with ordinality where nucleo.flow_match(value,p_purpose,p_source,p_region,p_category,minute_of_day) order by ordinality limit 1;
  if selected_rule->>'mode'='own' and exists(select 1 from nucleo.organization_memberships where organization_id=p_org and id=creator and state='active' and role_key in ('owner','administrator','manager','agent')) then assigned:=creator;
  elsif selected_rule->>'mode'='round_robin' then
   select count(*) into n from nucleo.flow_leads where organization_id=p_org and revision=rev and rule_index=idx and assigned_member is not null and global_team_target is null;
   assigned:=nucleo.flow_choose_target(p_org,null,selected_rule,n);
  elsif selected_rule->>'mode'='team' then
   select count(*) into n from nucleo.flow_leads where organization_id=p_org and revision=rev and rule_index=idx and global_team_target is not null;
   global_target:=nucleo.flow_choose_target(p_org,null,selected_rule,n);dest_team:=global_target;
  end if;
  if assigned is not null then dest_team:=nucleo.flow_member_team(p_org,assigned);end if;
 end if;
 if p_team is not null or global_target is not null then
  select revision into team_rev from nucleo.organization_teams where organization_id=p_org and id=dest_team;
  select rules into rr from nucleo.team_flow_versions where organization_id=p_org and team_id=dest_team and revision=team_rev;
  select value,ordinality::int into selected_rule,team_idx from jsonb_array_elements(coalesce(rr,'[]'::jsonb)) with ordinality where nucleo.flow_match(value,p_purpose,p_source,p_region,p_category,minute_of_day) order by ordinality limit 1;
  if selected_rule->>'mode'='own' and nucleo.flow_team_participant(p_org,dest_team,creator) then assigned:=creator;
  elsif selected_rule->>'mode'='round_robin' then
   select count(*) into n from nucleo.flow_leads where organization_id=p_org and team_id=dest_team and team_revision=team_rev and team_rule_index=team_idx and assigned_member is not null;
   assigned:=nucleo.flow_choose_target(p_org,dest_team,selected_rule,n);
  end if;
 end if;

 result_id:=gen_random_uuid();
 insert into nucleo.flow_leads(id,organization_id,name,contact,purpose,source,region,category,customer_user_id,listing_id,assigned_member,revision,rule_index,team_id,team_revision,team_rule_index,global_team_target)
 values(result_id,p_org,customer_name,btrim(p_contact),p_purpose,p_source,p_region,p_category,subject,listing,assigned,rev,idx,dest_team,team_rev,team_idx,global_target);
 return result_id;
end $$;
revoke all on function public.nucleo_crm_portal_interest(uuid,uuid,text,text) from public,anon,authenticated;
grant execute on function public.nucleo_crm_portal_interest(uuid,uuid,text,text) to authenticated;
commit;
