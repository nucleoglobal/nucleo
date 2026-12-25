-- Publish advertisement content immediately, without exposing draft storage or exact address.
begin;
create table nucleo.listing_moderation_blocks (
 listing_id uuid primary key references nucleo.listings(id),
 moderator_id uuid not null references auth.users(id),
 reason text not null check(char_length(btrim(reason)) between 3 and 1000),
 created_at timestamptz not null default now()
);
alter table nucleo.listing_moderation_blocks enable row level security;
revoke all on nucleo.listing_moderation_blocks from public,anon,authenticated;

create or replace function nucleo.release_is_current(r nucleo.release_requests)
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$
 select exists(select 1 from nucleo.listings l join nucleo.listing_details d on d.listing_id=l.id
 join nucleo.professional_verifications v on v.id=r.verification_id and v.organization_id=l.organization_id
 join nucleo.organizations o on o.id=l.organization_id
 join nucleo.organization_memberships m on m.id=r.requester_member_id and m.organization_id=l.organization_id
 where not exists(select 1 from nucleo.listing_moderation_blocks b where b.listing_id=l.id) and l.id=r.listing_id and l.organization_id=r.organization_id and l.version=r.listing_version and d.revision=r.intake_revision
 and v.state='verified' and o.state='active' and m.state='active'
 and r.policy_event_count=(select count(*) from nucleo.permission_change_events e where e.organization_id=r.organization_id));
$$;

create or replace view nucleo.public_eligible_offers as
 select distinct on (g.group_id,l.purpose,o.id)
 g.group_id,l.purpose,p.category,d.neighborhood,d.city,d.uf,d.bedrooms,d.parking,d.area_m2,
 l.price_cents,o.id as advertiser_id,o.public_name as advertiser_name,r.created_at as released_at, l.id as listing_id,l.title,d.description,d.features,d.suites,d.bathrooms,d.total_area_m2,d.condo_cents,d.iptu_annual_cents,d.furnishing,d.condition,d.occupancy
 from nucleo.public_listing_group_links g
 join nucleo.release_requests r on r.id=g.release_id and r.listing_id=g.listing_id
 join nucleo.listings l on l.id=g.listing_id
 join nucleo.canonical_properties p on p.id=l.property_id
 join nucleo.listing_details d on d.listing_id=l.id
 join nucleo.organizations o on o.id=l.organization_id
 where r.state='ready' and nucleo.release_is_current(r) and not exists(select 1 from nucleo.listing_moderation_blocks b where b.listing_id=l.id)
 order by g.group_id,l.purpose,o.id,r.created_at desc,r.id;
revoke all on nucleo.public_eligible_offers from public,anon,authenticated;


-- Only files belonging to currently public eligible offers are addressable.
-- The storage bucket remains private; anonymous users never obtain its paths.
create view nucleo.public_photo_assets as
 select o.group_id,o.purpose,o.listing_id,o.advertiser_id,s.id as photo_id,s.name as object_name,split_part(s.name,'/',2) as slot
 from nucleo.public_eligible_offers o
 join storage.objects s on s.bucket_id='nucleo-draft-photos'
 and s.name like o.listing_id::text||'/%'
 and s.name ~ '^[0-9a-f-]{36}/(0[1-9]|1[0-9]|2[0-5])$';
revoke all on nucleo.public_photo_assets from public,anon,authenticated;
create function nucleo.public_cover_photo(p_group uuid,p_purpose text)
returns uuid language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select photo_id from nucleo.public_photo_assets where group_id=p_group and purpose=p_purpose order by slot,photo_id limit 1; $$;
revoke all on function nucleo.public_cover_photo(uuid,text) from public,anon,authenticated;
-- Only a server-side media credential may resolve a storage path; route decodes,
-- resizes and strips metadata before returning bytes, and checks eligibility again.
create function public.nucleo_public_photo_path(p_photo uuid)
returns text language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select object_name from nucleo.public_photo_assets where photo_id=p_photo limit 1; $$;
revoke all on function public.nucleo_public_photo_path(uuid) from public,anon,authenticated;
grant execute on function public.nucleo_public_photo_path(uuid) to service_role;

create or replace function public.nucleo_public_catalog(
 p_purpose text default null,p_category text default null,p_location text default null,
 p_min_bedrooms integer default null,p_min_parking integer default null,p_max_price bigint default null,
 p_offset integer default 0,p_limit integer default 24
)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
begin
 if p_purpose is not null and p_purpose not in ('sale','rent') then raise exception 'invalid purpose' using errcode='22023';end if;
 if p_category is not null and p_category not in ('apartment','house','townhouse','land','commercial','rural','other') then raise exception 'invalid category' using errcode='22023';end if;
 if p_limit is null or p_limit not between 1 and 100 or p_offset is null or p_offset<0 or p_offset>10000000 or char_length(coalesce(p_location,''))>200
 or (p_min_bedrooms is not null and p_min_bedrooms not between 0 and 100) or (p_min_parking is not null and p_min_parking not between 0 and 100) or (p_max_price is not null and p_max_price not between 1 and 9007199254740991) then raise exception 'invalid filters' using errcode='22023';end if;
 return (
 with matched as (
 select * from nucleo.public_eligible_offers o
 where (p_purpose is null or o.purpose=p_purpose) and (p_category is null or o.category=p_category)
 and (p_location is null or position(nucleo.public_fold(btrim(p_location)) in nucleo.public_fold(o.neighborhood||', '||o.city||', '||o.uf))>0)
 and (p_min_bedrooms is null or o.bedrooms>=p_min_bedrooms) and (p_min_parking is null or o.parking>=p_min_parking)
 and (p_max_price is null or o.price_cents<=p_max_price)
 ), groups as (
 select group_id as id,purpose,category,min(neighborhood) as neighborhood,min(city) as city,min(uf) as uf,
 case when min(bedrooms)=max(bedrooms) then min(bedrooms) else null end as bedrooms,
 case when min(parking)=max(parking) then min(parking) else null end as parking,
 case when min(area_m2)=max(area_m2) then min(area_m2) else null end as area,
 min(price_cents) as price_cents,count(*) as advertiser_count,max(released_at) as released_at
 from matched group by group_id,purpose,category
 ), page as (select * from groups order by released_at desc,id,purpose offset p_offset limit p_limit)
 select jsonb_build_object('total',(select count(*) from groups),'items',(select coalesce(jsonb_agg(to_jsonb(page)||jsonb_build_object('cover_photo',nucleo.public_cover_photo(page.id,page.purpose)) order by released_at desc,id,purpose),'[]'::jsonb) from page))
 );
end $$;

create or replace function public.nucleo_public_property(p_group uuid,p_purpose text)
returns jsonb language sql stable security definer set search_path=pg_catalog,nucleo
as $$
 with offers as (select * from nucleo.public_eligible_offers where group_id=p_group and purpose=p_purpose),
 grouped as (
 select group_id as id,purpose,category,min(neighborhood) as neighborhood,min(city) as city,min(uf) as uf,
 case when min(bedrooms)=max(bedrooms) then min(bedrooms) else null end as bedrooms,
 case when min(parking)=max(parking) then min(parking) else null end as parking,
 case when min(area_m2)=max(area_m2) then min(area_m2) else null end as area,
 min(price_cents) as price_cents,count(*) as advertiser_count,max(released_at) as released_at
 from offers group by group_id,purpose,category
 )
 select to_jsonb(grouped)||jsonb_build_object(
 'cover_photo',nucleo.public_cover_photo(grouped.id,grouped.purpose),
 'offers',(select jsonb_agg(jsonb_build_object('id',advertiser_id,'name',advertiser_name,'price_cents',price_cents,
 'title',title,'description',description,'features',features,'bedrooms',bedrooms,'parking',parking,'area',area_m2,'suites',suites,'bathrooms',bathrooms,'total_area_m2',total_area_m2,
 'condo_cents',condo_cents,'iptu_annual_cents',iptu_annual_cents,'furnishing',furnishing,'condition',condition,'occupancy',occupancy,
 'photos',(select coalesce(jsonb_agg(a.photo_id order by a.slot,a.photo_id),'[]'::jsonb) from nucleo.public_photo_assets a where a.listing_id=offers.listing_id))
 order by advertiser_name,advertiser_id) from offers)) from grouped;
$$;

-- Post-publication moderation, not a publication queue. Retain the draft and
-- audit reason; the same blocked listing cannot be republished by its advertiser.
create function public.nucleo_control_moderate_listing(p_listing uuid,p_reason text)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare org uuid;
begin
 if not nucleo.is_platform_reviewer() then raise exception 'moderation unavailable' using errcode='42501';end if;
 select organization_id into org from nucleo.listings where id=p_listing for update;
 if org is null or exists(select 1 from nucleo.organization_memberships where organization_id=org and user_id=auth.uid())
 or not exists(select 1 from nucleo.public_eligible_offers where listing_id=p_listing) then raise exception 'moderation unavailable' using errcode='42501';end if;
 if p_reason is null or char_length(btrim(p_reason)) not between 3 and 1000 then raise exception 'invalid reason' using errcode='22023';end if;
 insert into nucleo.listing_moderation_blocks(listing_id,moderator_id,reason) values(p_listing,auth.uid(),btrim(p_reason));
end $$;
create function public.nucleo_control_flagged_offers()
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
begin
 if not nucleo.is_platform_reviewer() then raise exception 'moderation unavailable' using errcode='42501';end if;
 return (select coalesce(jsonb_agg(to_jsonb(x) order by x.title,x.listing_id),'[]'::jsonb) from (
 select distinct e.listing_id,e.title,e.advertiser_name as organization,e.group_id,e.purpose
 from nucleo.public_eligible_offers e
 where exists(select 1 from nucleo.release_duplicate_flags f join nucleo.release_requests r on r.id=f.request_id join nucleo.release_requests cr on cr.id=f.candidate_request_id where e.listing_id in (r.listing_id,cr.listing_id) and r.state='ready' and cr.state='ready' and nucleo.release_is_current(r) and nucleo.release_is_current(cr))
 and not exists(select 1 from nucleo.organization_memberships where organization_id=e.advertiser_id and user_id=auth.uid())
 ) x);
end $$;
revoke all on function public.nucleo_control_moderate_listing(uuid,text),public.nucleo_control_flagged_offers() from public,anon,authenticated;
grant execute on function public.nucleo_control_moderate_listing(uuid,text),public.nucleo_control_flagged_offers() to authenticated;
create or replace function public.nucleo_release_status(p_listing uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare l nucleo.listings%rowtype; m nucleo.organization_memberships%rowtype; r nucleo.release_requests%rowtype; scope_value text; mode_value text; eligible boolean; allowed boolean;
begin
 if not nucleo.can_read_draft(p_listing) then raise exception 'draft unavailable' using errcode='42501';end if;
 select * into l from nucleo.listings where id=p_listing;
 select * into m from nucleo.organization_memberships where organization_id=l.organization_id and user_id=auth.uid() and state='active';
 select effective_scope,approval_mode into scope_value,mode_value from nucleo.get_listing_action_policy(l.organization_id,'listing.publish');
 allowed:=coalesce(mode_value in ('direct','required') and (scope_value='organization' or (scope_value='own' and m.id=l.created_by_membership_id) or (scope_value='assigned' and m.id=l.assigned_membership_id)),false);
 if exists(select 1 from nucleo.listing_moderation_blocks where listing_id=p_listing) then allowed:=false;end if;
 eligible:=exists(select 1 from nucleo.professional_verifications v join nucleo.organizations o on o.id=v.organization_id where v.organization_id=l.organization_id and v.state='verified' and o.state='active');
 select * into r from nucleo.release_requests where listing_id=p_listing order by case when state in ('pending_internal','ready') then 0 else 1 end,created_at desc,id desc limit 1;
 return jsonb_build_object('verified',eligible,'complete',exists(select 1 from nucleo.listing_details where listing_id=p_listing),
 'allowed',allowed,'mode',mode_value,'state',case when exists(select 1 from nucleo.listing_moderation_blocks where listing_id=p_listing) then 'moderated' when r.state in ('pending_internal','ready') and not nucleo.release_is_current(r) then 'stale' else coalesce(r.state,'none') end,
 'request_id',r.id,'can_decide',coalesce(r.state='pending_internal' and nucleo.release_is_current(r) and m.role_key='owner' and r.requester_member_id<>m.id,false));
end $$;
create or replace function public.nucleo_panel_snapshot(p_org uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare
 member nucleo.organization_memberships%rowtype;
 org nucleo.organizations%rowtype;
 edit_scope text;
 edit_mode text;
 create_scope text;
 team_read boolean;
begin
 if not nucleo.is_active_member(p_org) then raise exception 'workspace unavailable' using errcode='42501'; end if;
 select * into member from nucleo.organization_memberships where organization_id=p_org and user_id=auth.uid() and state='active';
 select * into org from nucleo.organizations where id=p_org;
 select effective_scope,approval_mode into edit_scope,edit_mode from nucleo.get_listing_action_policy(p_org,'listing.edit_price');
 select effective_scope into create_scope from nucleo.get_listing_action_policy(p_org,'listing.create');
 team_read:=nucleo.can_read_team(p_org);
 return jsonb_build_object(
  'org',jsonb_build_object('id',org.id,'name',org.public_name,'kind',org.kind,'state',org.state,'role',member.role_key),
  'canCreate',create_scope in ('own','assigned','organization'),
  'canManage',member.role_key='owner',
  'canReadTeam',team_read,
  'draftCount',(select count(*) from nucleo.listings l where l.organization_id=p_org and nucleo.can_read_draft(l.id)),
  'pendingCount',(select count(*) from nucleo.listing_price_requests r where r.organization_id=p_org and r.state='pending' and nucleo.can_read_draft(r.listing_id)),
  'teamCount',case when team_read then (select count(*) from nucleo.organization_memberships m where m.organization_id=p_org and m.state='active') else null end,
  'listings',(select coalesce(jsonb_agg(to_jsonb(x) order by x.updated_at desc,x.id),'[]'::jsonb) from
    (select l.id,l.title,p.category,l.purpose,l.price_cents,l.version,l.updated_at,
       case when exists(select 1 from nucleo.listing_moderation_blocks b where b.listing_id=l.id) then 'moderated'
            when exists(select 1 from nucleo.public_eligible_offers e where e.listing_id=l.id) then 'published'
            when exists(select 1 from nucleo.release_requests r where r.listing_id=l.id and r.state='pending_internal' and nucleo.release_is_current(r)) then 'pending_internal'
            else 'draft' end as publication_state,
       (edit_mode in ('direct','required') and (edit_scope='organization' or (edit_scope='own' and l.created_by_membership_id=member.id) or (edit_scope='assigned' and l.assigned_membership_id=member.id))) as can_edit,
       edit_mode as edit_mode,
       (select exists(select 1 from nucleo.listing_price_requests r where r.listing_id=l.id and r.state='pending')) as pending
     from nucleo.listings l join nucleo.canonical_properties p on p.id=l.property_id
     where l.organization_id=p_org and nucleo.can_read_draft(l.id)
     order by l.updated_at desc,l.id limit 50) x),
  'requests',(select coalesce(jsonb_agg(to_jsonb(x) order by x.created_at desc,x.id),'[]'::jsonb) from
    (select r.id,l.title,r.old_price_cents,r.proposed_price_cents,r.reason,r.created_at,
       (member.role_key='owner' and r.requester_membership_id<>member.id) as can_approve,
       (member.role_key='owner') as can_reject
     from nucleo.listing_price_requests r join nucleo.listings l on l.id=r.listing_id
     where r.organization_id=p_org and r.state='pending' and nucleo.can_read_draft(r.listing_id)
     order by r.created_at desc,r.id limit 50) x),
  'team',case when team_read then
    (select coalesce(jsonb_agg(to_jsonb(x) order by x.name,x.id),'[]'::jsonb) from
      (select m.id,coalesce(p.display_name,'Membro sem perfil') as name,m.role_key as role,m.state,
           (m.user_id=auth.uid()) as self
       from nucleo.organization_memberships m left join nucleo.profiles p on p.user_id=m.user_id
       where m.organization_id=p_org and m.state='active' order by p.display_name,m.id limit 100) x)
    else '[]'::jsonb end,
  'policies',case when member.role_key='owner' then
    (select coalesce(jsonb_agg(jsonb_build_object('action',a.action_key,'role',a.target_role,'mode',a.mode) order by a.action_key,a.target_role),'[]'::jsonb)
      from nucleo.approval_policies a where a.organization_id=p_org and a.target_member is null)
    else '[]'::jsonb end
 );
end $$;

commit;
