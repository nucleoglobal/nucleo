-- Company-wide commercial visibility, separate from private management.
begin;
create function public.nucleo_shared_portfolio_search(p_org uuid,p_query text default '',p_purpose text default null,p_category text default null,p_availability text default null,p_member uuid default null,p_min bigint default null,p_max bigint default null,p_page integer default 1,p_view text default 'general')
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare actor uuid;
begin
 if not nucleo.is_active_member(p_org) then raise exception 'workspace unavailable' using errcode='42501';end if;
 select id into actor from nucleo.organization_memberships where organization_id=p_org and user_id=auth.uid() and state='active';
 if p_view is null or p_view not in ('general','team','mine') then raise exception 'invalid portfolio view' using errcode='22023';end if;
 if char_length(coalesce(p_query,''))>200 or p_page is null or p_page<1 or p_page>1000000 or p_min<0 or p_max<0 or p_min>p_max
 or (p_purpose is not null and p_purpose not in ('sale','rent')) or (p_category is not null and p_category not in ('apartment','house','townhouse','land','commercial','rural','other'))
 or (p_availability is not null and p_availability not in ('available','reserved','unavailable','sold','rented','archived')) then raise exception 'invalid filters' using errcode='22023';end if;
 return (with visible as (
 select l.id,l.reference_code,l.title,l.purpose,p.category,l.price_cents,case when nucleo.can_read_draft(l.id) then l.version else 0 end as version,l.updated_at,l.availability,l.assigned_membership_id as assigned_id,coalesce(pr.display_name,'Membro sem perfil') as assigned_name,
 d.neighborhood,d.city,d.uf,nucleo.can_read_draft(l.id) as private_access
 from nucleo.listings l join nucleo.canonical_properties p on p.id=l.property_id left join nucleo.listing_details d on d.listing_id=l.id
 join nucleo.organization_memberships m on m.id=l.assigned_membership_id left join nucleo.profiles pr on pr.user_id=m.user_id
 where l.organization_id=p_org
 and (nucleo.can_read_draft(l.id) or exists(select 1 from nucleo.public_eligible_offers e where e.listing_id=l.id))
 and (p_view='general' or (p_view='mine' and actor in (l.created_by_membership_id,l.assigned_membership_id))
 or (p_view='team' and exists(
 select 1 from nucleo.organization_teams t where t.organization_id=p_org
 and (t.manager_member_id=actor or exists(select 1 from nucleo.organization_team_members tm where tm.organization_id=p_org and tm.team_id=t.id and tm.member_id=actor))
 and (t.manager_member_id=l.assigned_membership_id or exists(select 1 from nucleo.organization_team_members tm where tm.organization_id=p_org and tm.team_id=t.id and tm.member_id=l.assigned_membership_id))
 )))
 ), filtered as (
 select * from visible where (btrim(coalesce(p_query,''))='' or (regexp_replace(upper(btrim(p_query)), '[[:space:]-]', '', 'g') = replace(reference_code,'-','')) or position(nucleo.public_fold(btrim(p_query)) in nucleo.public_fold(title||' '||coalesce(neighborhood,'')||' '||coalesce(city,'')))>0)
 and (p_purpose is null or purpose=p_purpose) and (p_category is null or category=p_category) and (p_availability is null or availability=p_availability)
 and (p_member is null or assigned_id=p_member) and (p_min is null or price_cents>=p_min) and (p_max is null or price_cents<=p_max)
 ), page as (select * from filtered order by updated_at desc,id offset (p_page-1)*30 limit 30),
 page_data as (select page.*,
 case when page.private_access then (public.nucleo_photo_order(page.id))[1] end as cover_slot,
 (select a.photo_id from nucleo.public_photo_assets a where a.listing_id=page.id order by a.photo_rank,a.photo_id limit 1) as cover_photo,
 case when exists(select 1 from nucleo.listing_moderation_blocks b where b.listing_id=page.id) then 'moderated'
 when exists(select 1 from nucleo.public_eligible_offers e where e.listing_id=page.id) then 'published'
 when exists(select 1 from nucleo.release_requests r where r.listing_id=page.id and r.state='pending_internal' and nucleo.release_is_current(r)) then 'pending_internal' else 'draft' end as publication_state,
 nucleo.portfolio_mode(page.id,'listing.edit_price') in ('direct','required') as can_edit,nucleo.portfolio_mode(page.id,'listing.edit_price') as edit_mode,
 page.private_access and exists(select 1 from nucleo.listing_price_requests r where r.listing_id=page.id and r.state='pending') as pending,
 page.private_access and exists(select 1 from nucleo.portfolio_change_requests r where r.listing_id=page.id and r.state='pending') as management_pending
 from page)
 select jsonb_build_object('total',(select count(*) from filtered),'items',(select coalesce(jsonb_agg(to_jsonb(page_data) order by updated_at desc,id),'[]'::jsonb) from page_data),
 'members',(select coalesce(jsonb_agg(to_jsonb(x) order by x.name,x.id),'[]'::jsonb) from (select distinct assigned_id as id,assigned_name as name from visible) x),
 'counts',(select coalesce(jsonb_object_agg(availability,n),'{}'::jsonb) from (select availability,count(*) n from visible group by availability) x)));
end $$;


-- Read-only commercial projection. No direct table grant, owner contact, address,
-- document, private storage path, internal terms, audit or mutation permission.
create function public.nucleo_shared_listing_detail(p_listing uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
begin
 if not exists(select 1 from nucleo.listings l where l.id=p_listing and nucleo.is_active_member(l.organization_id)) then
  raise exception 'listing unavailable' using errcode='42501';end if;
 return (select jsonb_build_object(
 'id',l.id,'organization_id',l.organization_id,'reference_code',l.reference_code,'title',e.title,
 'purpose',e.purpose,'category',e.category,'price_cents',e.price_cents,'availability',l.availability,
 'group_id',e.group_id,'neighborhood',e.neighborhood,'city',e.city,'uf',e.uf,
 'assigned_name',coalesce(pr.display_name,'Membro sem perfil'),'description',e.description,'features',e.features,
 'bedrooms',e.bedrooms,'bathrooms',e.bathrooms,'suites',e.suites,'parking',e.parking,'area_m2',e.area_m2,
 'total_area_m2',e.total_area_m2,'condo_cents',e.condo_cents,'iptu_annual_cents',e.iptu_annual_cents,
 'furnishing',e.furnishing,'condition',e.condition,'occupancy',e.occupancy,
 'photos',(select coalesce(jsonb_agg(a.photo_id order by a.photo_rank,a.photo_id),'[]'::jsonb) from nucleo.public_photo_assets a where a.listing_id=l.id))
 from nucleo.public_eligible_offers e join nucleo.listings l on l.id=e.listing_id
 join nucleo.organization_memberships m on m.id=l.assigned_membership_id
 left join nucleo.profiles pr on pr.user_id=m.user_id where l.id=p_listing);
end $$;
revoke all on function public.nucleo_shared_portfolio_search(uuid,text,text,text,text,uuid,bigint,bigint,integer,text),public.nucleo_shared_listing_detail(uuid) from public,anon,authenticated;
grant execute on function public.nucleo_shared_portfolio_search(uuid,text,text,text,text,uuid,bigint,bigint,integer,text),public.nucleo_shared_listing_detail(uuid) to authenticated;
commit;
