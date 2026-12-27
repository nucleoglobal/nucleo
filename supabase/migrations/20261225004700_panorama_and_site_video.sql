begin;
create or replace function nucleo.site_valid(p_config jsonb)
returns boolean language sql immutable set search_path=pg_catalog
as $$
 select coalesce(jsonb_typeof(p_config)='object' and p_config ?& array['slug','model','brand','title','subtitle','accent'] and
  (p_config-array['slug','model','brand','title','subtitle','accent','header'])='{}'::jsonb and
  (not (p_config ? 'header') or (jsonb_typeof(p_config->'header')='string' and p_config->>'header' in ('theme','light','dark'))) and
  jsonb_typeof(p_config->'slug')='string' and p_config->>'slug' ~ '^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$' and p_config->>'slug' not like '%--%' and
  p_config->>'slug' not in ('admin','api','painel','nucleo','www','control','login','preview') and
  jsonb_typeof(p_config->'model')='string' and p_config->>'model' in ('panorama','signature','essence','urban','elevate','living') and
  jsonb_typeof(p_config->'brand')='string' and char_length(btrim(p_config->>'brand')) between 2 and 80 and
  jsonb_typeof(p_config->'title')='string' and char_length(btrim(p_config->>'title')) between 3 and 120 and
  jsonb_typeof(p_config->'subtitle')='string' and char_length(btrim(p_config->>'subtitle')) between 3 and 240 and
  jsonb_typeof(p_config->'accent')='string' and (p_config->>'accent'='' or p_config->>'accent' ~ '^#[0-9a-fA-F]{6}$') and
  not (((p_config->>'brand') || (p_config->>'title') || (p_config->>'subtitle')) ~ '[[:cntrl:]]'),false);
 $$;

-- Background video is a private, independently versioned site asset.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('nucleo-site-videos','nucleo-site-videos',false,26214400,array['video/mp4']);
alter table nucleo.agency_sites add column draft_video_id uuid, add column published_video_id uuid;
create unique index agency_site_video_draft_unique on nucleo.agency_sites(draft_video_id) where draft_video_id is not null;
create unique index agency_site_video_public_unique on nucleo.agency_sites(published_video_id) where published_video_id is not null;
create or replace function nucleo.site_cover_publish()
returns trigger language plpgsql set search_path=pg_catalog,nucleo
as $$ begin
 if new.published is null then new.published_cover_id:=null;new.published_logo_id:=null;new.published_video_id:=null;
 elsif new.published_at is distinct from old.published_at then new.published_cover_id:=new.draft_cover_id;new.published_logo_id:=new.draft_logo_id;new.published_video_id:=new.draft_video_id;end if;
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
 'published_logo_id',(select published_logo_id from nucleo.agency_sites where organization_id=p_org),
 'draft_video_id',(select draft_video_id from nucleo.agency_sites where organization_id=p_org),
 'published_video_id',(select published_video_id from nucleo.agency_sites where organization_id=p_org));
end $$;
create or replace function public.nucleo_site_public(p_slug text)
returns jsonb language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select nucleo.site_metadata(s.organization_id,s.published)||jsonb_build_object('cover_id',s.published_cover_id,'logo_id',s.published_logo_id,'video_id',s.published_video_id)
 from nucleo.agency_sites s where s.published_slug=p_slug and nucleo.site_is_live(s.organization_id); $$;
create or replace function public.nucleo_site_preview(p_org uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.site_manage(p_org) then raise exception 'site denied' using errcode='42501';end if;
 return (select nucleo.site_metadata(p_org,s.draft)||jsonb_build_object('cover_id',s.draft_cover_id,'logo_id',s.draft_logo_id,'video_id',s.draft_video_id) from nucleo.agency_sites s where s.organization_id=p_org);
end $$;
create table nucleo.site_video_upload_claims(organization_id uuid primary key references nucleo.organizations(id),claimed_at timestamptz not null);
alter table nucleo.site_video_upload_claims enable row level security;
revoke all on nucleo.site_video_upload_claims from public,anon,authenticated,service_role;
create function public.nucleo_site_video_claim(p_org uuid,p_revision bigint)
returns boolean language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.site_manage(p_org) then raise exception 'site denied' using errcode='42501';end if;
 if not exists(select 1 from nucleo.agency_sites where organization_id=p_org and revision=p_revision) then return false;end if;
 insert into nucleo.site_video_upload_claims(organization_id,claimed_at) values(p_org,clock_timestamp())
 on conflict(organization_id) do update set claimed_at=excluded.claimed_at where site_video_upload_claims.claimed_at<clock_timestamp()-interval '30 seconds';
 return found;
end $$;
create function public.nucleo_site_video_set(p_org uuid,p_revision bigint,p_video uuid)
returns jsonb language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.site_manage(p_org) then raise exception 'site denied' using errcode='42501';end if;
 perform pg_advisory_xact_lock(hashtextextended(p_org::text,29029));
 if not nucleo.site_manage(p_org) then raise exception 'site denied' using errcode='42501';end if;
 if p_video is not null and not exists(select 1 from storage.objects o where o.bucket_id='nucleo-site-videos' and o.name=p_org::text||'/'||p_video::text||'.mp4') then raise exception 'video denied' using errcode='42501';end if;
 update nucleo.agency_sites set draft_video_id=p_video,revision=revision+1,updated_at=clock_timestamp()
 where organization_id=p_org and revision=p_revision;
 if not found then raise exception 'stale version' using errcode='40001';end if;
 insert into nucleo.agency_site_events(organization_id,actor_id,event,revision) values(p_org,auth.uid(),'saved',p_revision+1);
 return public.nucleo_site_snapshot(p_org);
end $$;
create function public.nucleo_site_video_public_path(p_video uuid)
returns text language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select s.organization_id::text||'/'||p_video::text||'.mp4' from nucleo.agency_sites s
 where s.published_video_id=p_video and s.published is not null and nucleo.site_is_live(s.organization_id); $$;
create function public.nucleo_site_video_draft_path(p_video uuid)
returns text language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select s.organization_id::text||'/'||p_video::text||'.mp4' from nucleo.agency_sites s
 where s.draft_video_id=p_video and nucleo.site_manage(s.organization_id); $$;
revoke all on function public.nucleo_site_video_claim(uuid,bigint),public.nucleo_site_video_set(uuid,bigint,uuid),public.nucleo_site_video_public_path(uuid),public.nucleo_site_video_draft_path(uuid) from public,anon,authenticated,service_role;
grant execute on function public.nucleo_site_video_claim(uuid,bigint),public.nucleo_site_video_set(uuid,bigint,uuid),public.nucleo_site_video_draft_path(uuid) to authenticated;
grant execute on function public.nucleo_site_video_public_path(uuid) to service_role;
commit;
