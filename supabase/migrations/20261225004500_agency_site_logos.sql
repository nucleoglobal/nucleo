begin;
-- Site logo is independent of the user's profile photo and the current live site.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('nucleo-site-logos','nucleo-site-logos',false,5242880,array['image/webp']);
alter table nucleo.agency_sites add column draft_logo_id uuid, add column published_logo_id uuid;
create unique index agency_site_logo_draft_unique on nucleo.agency_sites(draft_logo_id) where draft_logo_id is not null;
create unique index agency_site_logo_public_unique on nucleo.agency_sites(published_logo_id) where published_logo_id is not null;
create or replace function nucleo.site_cover_publish()
returns trigger language plpgsql set search_path=pg_catalog,nucleo
as $$ begin
 if new.published is null then new.published_cover_id:=null;new.published_logo_id:=null;
 elsif new.published_at is distinct from old.published_at then new.published_cover_id:=new.draft_cover_id;new.published_logo_id:=new.draft_logo_id;end if;
 return new;
end $$;
create or replace function public.nucleo_site_snapshot(p_org uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.site_manage(p_org) then raise exception 'site denied' using errcode='42501';end if;
 return jsonb_build_object('draft',(select draft from nucleo.agency_sites where organization_id=p_org),
 'published',(select published from nucleo.agency_sites where organization_id=p_org),
 'revision',coalesce((select revision from nucleo.agency_sites where organization_id=p_org),0),
 'can_publish',nucleo.site_is_live(p_org),
 'inventory_count',(select count(*) from nucleo.public_eligible_offers where advertiser_id=p_org),
 'reserved_slug',(select reserved_slug from nucleo.agency_sites where organization_id=p_org),
 'published_at',(select published_at from nucleo.agency_sites where organization_id=p_org),
 'draft_cover_id',(select draft_cover_id from nucleo.agency_sites where organization_id=p_org),
 'published_cover_id',(select published_cover_id from nucleo.agency_sites where organization_id=p_org),
 'draft_logo_id',(select draft_logo_id from nucleo.agency_sites where organization_id=p_org),
 'published_logo_id',(select published_logo_id from nucleo.agency_sites where organization_id=p_org));
end $$;
create or replace function public.nucleo_site_public(p_slug text)
returns jsonb language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select nucleo.site_metadata(s.organization_id,s.published)||jsonb_build_object('cover_id',s.published_cover_id,'logo_id',s.published_logo_id)
 from nucleo.agency_sites s where s.published_slug=p_slug and nucleo.site_is_live(s.organization_id); $$;
create or replace function public.nucleo_site_preview(p_org uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.site_manage(p_org) then raise exception 'site denied' using errcode='42501';end if;
 return (select nucleo.site_metadata(p_org,s.draft)||jsonb_build_object('cover_id',s.draft_cover_id,'logo_id',s.draft_logo_id) from nucleo.agency_sites s where s.organization_id=p_org);
end $$;
create table nucleo.site_logo_upload_claims(organization_id uuid primary key references nucleo.organizations(id),claimed_at timestamptz not null);
alter table nucleo.site_logo_upload_claims enable row level security;
revoke all on nucleo.site_logo_upload_claims from public,anon,authenticated,service_role;
create function public.nucleo_site_logo_claim(p_org uuid,p_revision bigint)
returns boolean language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.site_manage(p_org) then raise exception 'site denied' using errcode='42501';end if;
 if not exists(select 1 from nucleo.agency_sites where organization_id=p_org and revision=p_revision) then return false;end if;
 insert into nucleo.site_logo_upload_claims(organization_id,claimed_at) values(p_org,clock_timestamp())
 on conflict(organization_id) do update set claimed_at=excluded.claimed_at where site_logo_upload_claims.claimed_at<clock_timestamp()-interval '10 seconds';
 return found;
end $$;
create function public.nucleo_site_logo_set(p_org uuid,p_revision bigint,p_logo uuid)
returns jsonb language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.site_manage(p_org) then raise exception 'site denied' using errcode='42501';end if;
 perform pg_advisory_xact_lock(hashtextextended(p_org::text,29029));
 if not nucleo.site_manage(p_org) then raise exception 'site denied' using errcode='42501';end if;
 if p_logo is not null and not exists(select 1 from storage.objects o where o.bucket_id='nucleo-site-logos' and o.name=p_org::text||'/'||p_logo::text||'.webp') then raise exception 'logo denied' using errcode='42501';end if;
 update nucleo.agency_sites set draft_logo_id=p_logo,revision=revision+1,updated_at=clock_timestamp()
 where organization_id=p_org and revision=p_revision;
 if not found then raise exception 'stale version' using errcode='40001';end if;
 insert into nucleo.agency_site_events(organization_id,actor_id,event,revision) values(p_org,auth.uid(),'saved',p_revision+1);
 return public.nucleo_site_snapshot(p_org);
end $$;
create function public.nucleo_site_logo_public_path(p_logo uuid)
returns text language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select s.organization_id::text||'/'||p_logo::text||'.webp' from nucleo.agency_sites s
 where s.published_logo_id=p_logo and s.published is not null and nucleo.site_is_live(s.organization_id); $$;
create function public.nucleo_site_logo_draft_path(p_logo uuid)
returns text language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select s.organization_id::text||'/'||p_logo::text||'.webp' from nucleo.agency_sites s
 where s.draft_logo_id=p_logo and nucleo.site_manage(s.organization_id); $$;
revoke all on function public.nucleo_site_logo_claim(uuid,bigint),public.nucleo_site_logo_set(uuid,bigint,uuid),public.nucleo_site_logo_public_path(uuid),public.nucleo_site_logo_draft_path(uuid) from public,anon,authenticated,service_role;
grant execute on function public.nucleo_site_logo_claim(uuid,bigint),public.nucleo_site_logo_set(uuid,bigint,uuid),public.nucleo_site_logo_draft_path(uuid) to authenticated;
grant execute on function public.nucleo_site_logo_public_path(uuid) to service_role;
commit;
