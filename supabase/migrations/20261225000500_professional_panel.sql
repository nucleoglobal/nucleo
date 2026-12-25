-- Narrow public API for the professional workspace; no private schema exposure.
begin;
create function public.nucleo_my_organizations()
returns jsonb language sql stable security definer set search_path=pg_catalog,nucleo
as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',o.id,'name',o.public_name,'kind',o.kind,'state',o.state,'role',m.role_key) order by o.public_name,o.id),'[]'::jsonb)
 from nucleo.organizations o join nucleo.organization_memberships m on m.organization_id=o.id
 where m.user_id=auth.uid() and m.state='active' and o.state in ('pending','active');
$$;

create function public.nucleo_panel_snapshot(p_org uuid)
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

-- Invoker wrappers retain the original functions' subject and authorization checks.
create function public.nucleo_panel_create_draft(p_org uuid,p_category text,p_purpose text,p_title text,p_price_cents bigint)
returns uuid language sql security invoker set search_path=pg_catalog,nucleo
as $$ select nucleo.create_listing_draft(p_org,p_category,p_purpose,p_title,p_price_cents); $$;
create function public.nucleo_panel_change_price(p_listing uuid,p_base_version bigint,p_price_cents bigint,p_reason text)
returns table(outcome text,request_id uuid) language sql security invoker set search_path=pg_catalog,nucleo
as $$ select * from nucleo.change_draft_price(p_listing,p_base_version,p_price_cents,p_reason); $$;
create function public.nucleo_panel_decide_price(p_request uuid,p_approve boolean,p_reason text)
returns text language sql security invoker set search_path=pg_catalog,nucleo
as $$ select nucleo.decide_price_request(p_request,p_approve,p_reason); $$;
create function public.nucleo_panel_set_role(p_org uuid,p_member uuid,p_role text)
returns void language sql security invoker set search_path=pg_catalog,nucleo
as $$ select nucleo.set_member_role(p_org,p_member,p_role); $$;
create function public.nucleo_panel_set_permission(p_org uuid,p_member uuid,p_action text,p_scope text)
returns void language sql security invoker set search_path=pg_catalog,nucleo
as $$ select nucleo.set_member_permission(p_org,p_member,p_action,p_scope); $$;
create function public.nucleo_panel_set_policy(p_org uuid,p_action text,p_role text,p_mode text)
returns void language sql security invoker set search_path=pg_catalog,nucleo
as $$ select nucleo.set_approval_policy(p_org,p_action,p_role,null,p_mode); $$;

revoke all on function public.nucleo_my_organizations(),public.nucleo_panel_snapshot(uuid),public.nucleo_panel_create_draft(uuid,text,text,text,bigint),public.nucleo_panel_change_price(uuid,bigint,bigint,text),public.nucleo_panel_decide_price(uuid,boolean,text),public.nucleo_panel_set_role(uuid,uuid,text),public.nucleo_panel_set_permission(uuid,uuid,text,text),public.nucleo_panel_set_policy(uuid,text,text,text) from public,anon,authenticated;
grant execute on function public.nucleo_my_organizations(),public.nucleo_panel_snapshot(uuid),public.nucleo_panel_create_draft(uuid,text,text,text,bigint),public.nucleo_panel_change_price(uuid,bigint,bigint,text),public.nucleo_panel_decide_price(uuid,boolean,text),public.nucleo_panel_set_role(uuid,uuid,text),public.nucleo_panel_set_permission(uuid,uuid,text,text),public.nucleo_panel_set_policy(uuid,text,text,text) to authenticated;
commit;
