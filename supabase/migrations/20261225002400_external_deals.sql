begin;
-- External negotiations are private commercial records, not portal inventory.
alter table nucleo.commercial_deals
 alter column listing_id drop not null,
 alter column reference_code drop not null,
 add column property_origin text not null default 'internal',
 add column external_partner text,
 add constraint commercial_deal_property_origin_check check(
   (property_origin='internal' and listing_id is not null and reference_code is not null and external_partner is null)
   or (property_origin='external' and listing_id is null and char_length(btrim(listing_title)) between 1 and 180
       and (reference_code is null or char_length(btrim(reference_code)) between 1 and 80)
       and (external_partner is null or char_length(btrim(external_partner)) between 1 and 180))
 );

-- A request UUID prevents retry duplicates; distinct external negotiations may have the same description.
create function public.nucleo_deal_create_external(p_org uuid,p_lead uuid,p_id uuid,p_title text,p_partner text,p_reference text)
returns uuid language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare m nucleo.organization_memberships; l nucleo.flow_leads; existing_deal nucleo.commercial_deals; normalized_title text; normalized_partner text; normalized_reference text;
begin
 m:=nucleo.crm_member(p_org);
 if m.id is null then raise exception 'deals unavailable' using errcode='42501';end if;
 perform nucleo.lock_flow_org(p_org);
 m:=nucleo.crm_member(p_org);
 select fl.* into l from nucleo.flow_leads fl where fl.organization_id=p_org and fl.id=p_lead;
 if m.id is null or l.id is null or not nucleo.crm_visible(l,m) or coalesce(l.crm_responsible_member,l.assigned_member) is null then raise exception 'lead unavailable' using errcode='42501';end if;
 normalized_title:=btrim(p_title);
 normalized_partner:=nullif(btrim(p_partner),'');
 normalized_reference:=nullif(btrim(p_reference),'');
 if p_id is null or normalized_title is null or char_length(normalized_title) not between 1 and 180 or normalized_title !~ '[^[:space:]]' or char_length(normalized_partner)>180 or char_length(normalized_reference)>80 then raise exception 'invalid external property' using errcode='22023';end if;
 select d.* into existing_deal from nucleo.commercial_deals d where d.id=p_id and d.organization_id=p_org and d.lead_id=p_lead and d.property_origin='external';
 if existing_deal.id is not null then
  if existing_deal.listing_title is distinct from normalized_title or existing_deal.external_partner is distinct from normalized_partner or existing_deal.reference_code is distinct from normalized_reference then raise exception 'request already used' using errcode='22023';end if;
  return existing_deal.id;
 end if;
 insert into nucleo.commercial_deals(id,organization_id,lead_id,listing_id,purpose,listing_title,reference_code,property_origin,external_partner,created_by)
 values(p_id,p_org,p_lead,null,l.purpose,normalized_title,normalized_reference,'external',normalized_partner,auth.uid());
 insert into nucleo.commercial_deal_events(deal_id,actor_id,event,after_data) values(p_id,auth.uid(),'created',jsonb_build_object('property_origin','external','lead_id',p_lead,'listing_title',normalized_title,'external_partner',normalized_partner,'reference_code',normalized_reference));
 return p_id;
end $$;
revoke all on function public.nucleo_deal_create_external(uuid,uuid,uuid,text,text,text) from public,anon,authenticated;
grant execute on function public.nucleo_deal_create_external(uuid,uuid,uuid,text,text,text) to authenticated;

create or replace function public.nucleo_deal_search(p_org uuid,p_view text,p_state text,p_query text,p_page int)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare m nucleo.organization_memberships;
begin
 m:=nucleo.crm_member(p_org);
 if m.id is null then raise exception 'deals unavailable' using errcode='42501';end if;
 if p_view is null or p_view not in ('all','mine','team') or p_state is null or p_state not in ('all','open','closed','cancelled','agenda') or p_query is null or char_length(p_query)>200 or p_page is null or p_page not between 1 and 1000000 then raise exception 'invalid filters' using errcode='22023';end if;
 return (with visible as (
 select d.id,d.lead_id,d.listing_id,d.listing_title,d.reference_code,d.property_origin,d.external_partner,d.purpose,d.state,d.final_cents,d.closed_on,d.updated_at,d.revision,l.name as customer,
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
 select v.* from visible v where (p_state='all' or v.state=p_state or (p_state='agenda' and v.state='open' and v.next_visit is not null)) and (btrim(p_query)='' or position(nucleo.public_fold(btrim(p_query)) in nucleo.public_fold(v.customer||' '||coalesce(v.reference_code,'')||' '||v.listing_title||' '||coalesce(v.external_partner,'')||' '||v.responsible))>0)
 ), pg as (select f.* from filtered f order by case when p_state='agenda' then f.next_visit end asc,f.updated_at desc,f.id offset (p_page-1)*30 limit 30)
 select jsonb_build_object('total',(select count(*) from filtered),'counts',jsonb_build_object('all',count(*),'open',count(*) filter(where v.state='open'),'closed',count(*) filter(where v.state='closed'),'cancelled',count(*) filter(where v.state='cancelled'),'agenda',count(*) filter(where v.state='open' and v.next_visit is not null)),
 'items',(select coalesce(jsonb_agg(to_jsonb(pg) order by case when p_state='agenda' then pg.next_visit end asc,pg.updated_at desc,pg.id),'[]'::jsonb) from pg)) from visible v);
end $$;

create or replace function public.nucleo_deal_detail(p_org uuid,p_deal uuid,p_page int)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare m nucleo.organization_memberships; d nucleo.commercial_deals; l nucleo.flow_leads;
begin
 m:=nucleo.crm_member(p_org);
 select x.* into d from nucleo.commercial_deals x where x.organization_id=p_org and x.id=p_deal;
 select fl.* into l from nucleo.flow_leads fl where fl.organization_id=p_org and fl.id=d.lead_id;
 if m.id is null or d.id is null or not nucleo.crm_visible(l,m) then raise exception 'deal unavailable' using errcode='42501';end if;
 if p_page is null or p_page not between 1 and 1000000 then raise exception 'invalid page' using errcode='22023';end if;
 return jsonb_build_object('id',d.id,'lead_id',d.lead_id,'listing_title',d.listing_title,'reference_code',d.reference_code,'property_origin',d.property_origin,'external_partner',d.external_partner,'customer',l.name,'purpose',d.purpose,'state',d.state,'revision',d.revision,'final_cents',d.final_cents,'closed_on',d.closed_on,
 'can_reopen',m.role_key in ('owner','administrator'),
 'events',(select coalesce(jsonb_agg(to_jsonb(ev) order by ev.occurred_at desc,ev.id),'[]'::jsonb) from (select e.id,e.event,e.occurred_at,coalesce(pr.display_name,'Membro') as actor,coalesce(e.after_data->>'operation_note','') as note from nucleo.commercial_deal_events e left join nucleo.profiles pr on pr.user_id=e.actor_id where e.deal_id=d.id order by e.occurred_at desc,e.id limit 30) ev),
 'total',(select count(*) from nucleo.commercial_deal_items i where i.deal_id=d.id),
 'items',(select coalesce(jsonb_agg(to_jsonb(x) order by x.created_at desc,x.id),'[]'::jsonb) from (select i.id,i.kind,i.state,i.scheduled_at,i.amount_cents,i.note,i.created_at from nucleo.commercial_deal_items i where i.deal_id=d.id order by i.created_at desc,i.id offset (p_page-1)*30 limit 30) x));
end $$;

commit;
