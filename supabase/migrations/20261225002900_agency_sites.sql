begin;
-- One logical site per organization. Draft and published configuration are
-- independent; customers never see unpublished edits or private inventory.
create table nucleo.agency_sites(
 organization_id uuid primary key references nucleo.organizations(id),
 draft jsonb not null,
 published jsonb,
 published_slug text unique,
 reserved_slug text unique,
 revision bigint not null default 1,
 updated_at timestamptz not null default clock_timestamp(),
 published_at timestamptz,
 check ((published is null)=(published_slug is null)),
 check (published_slug is null or (published_slug=(published->>'slug') and published_slug=reserved_slug))
);
create table nucleo.agency_site_events(
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references nucleo.organizations(id),
 actor_id uuid not null references auth.users(id), event text not null check(event in ('saved','published','unpublished')),
 revision bigint not null, occurred_at timestamptz not null default clock_timestamp()
);
create table nucleo.agency_site_ai_claims(
 organization_id uuid primary key references nucleo.organizations(id), claimed_at timestamptz not null
);
alter table nucleo.agency_sites enable row level security;
alter table nucleo.agency_site_events enable row level security;
alter table nucleo.agency_site_ai_claims enable row level security;
revoke all on nucleo.agency_sites,nucleo.agency_site_events,nucleo.agency_site_ai_claims from public,anon,authenticated;

create function nucleo.site_manage(p_org uuid)
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select nucleo.is_org_owner(p_org) or nucleo.integration_manage(p_org); $$;
create function nucleo.site_is_live(p_org uuid)
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select exists(select 1 from nucleo.organizations o where o.id=p_org and o.state='active' and exists(select 1 from nucleo.professional_verifications v where v.organization_id=o.id and v.state='verified')); $$;
create function nucleo.site_valid(p_config jsonb)
returns boolean language sql immutable set search_path=pg_catalog
as $$
 select coalesce(jsonb_typeof(p_config)='object' and p_config ?& array['slug','model','brand','title','subtitle','accent'] and
  (p_config-array['slug','model','brand','title','subtitle','accent'])='{}'::jsonb and
  jsonb_typeof(p_config->'slug')='string' and p_config->>'slug' ~ '^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$' and p_config->>'slug' not like '%--%' and
  p_config->>'slug' not in ('admin','api','painel','nucleo','www','control','login','preview') and
  jsonb_typeof(p_config->'model')='string' and p_config->>'model' in ('signature','essence','urban','elevate','living') and
  jsonb_typeof(p_config->'brand')='string' and char_length(btrim(p_config->>'brand')) between 2 and 80 and
  jsonb_typeof(p_config->'title')='string' and char_length(btrim(p_config->>'title')) between 3 and 120 and
  jsonb_typeof(p_config->'subtitle')='string' and char_length(btrim(p_config->>'subtitle')) between 3 and 240 and
  jsonb_typeof(p_config->'accent')='string' and (p_config->>'accent'='' or p_config->>'accent' ~ '^#[0-9a-fA-F]{6}$') and
  not (((p_config->>'brand') || (p_config->>'title') || (p_config->>'subtitle')) ~ '[[:cntrl:]]'),false);
 $$;
create function public.nucleo_site_snapshot(p_org uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.site_manage(p_org) then raise exception 'site denied' using errcode='42501';end if;
 return jsonb_build_object('draft',(select draft from nucleo.agency_sites where organization_id=p_org),
 'published',(select published from nucleo.agency_sites where organization_id=p_org),
 'revision',coalesce((select revision from nucleo.agency_sites where organization_id=p_org),0),
 'can_publish',nucleo.site_is_live(p_org),
 'inventory_count',(select count(*) from nucleo.public_eligible_offers where advertiser_id=p_org),
 'reserved_slug',(select reserved_slug from nucleo.agency_sites where organization_id=p_org),
 'published_at',(select published_at from nucleo.agency_sites where organization_id=p_org));
end $$;
create function public.nucleo_site_save(p_org uuid,p_revision bigint,p_config jsonb,p_publish boolean)
returns jsonb language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare current_site nucleo.agency_sites%rowtype; next_revision bigint;
begin
 if not nucleo.site_manage(p_org) then raise exception 'site denied' using errcode='42501';end if;
 if not nucleo.site_valid(p_config) or p_publish is null or p_revision is null then raise exception 'invalid site config' using errcode='22023';end if;
 perform pg_advisory_xact_lock(hashtextextended(p_org::text,29029));
 if not nucleo.site_manage(p_org) or (p_publish and not nucleo.site_is_live(p_org)) then raise exception 'site denied' using errcode='42501';end if;
 select * into current_site from nucleo.agency_sites where organization_id=p_org;
 if coalesce(current_site.revision,0)<>p_revision then raise exception 'stale version' using errcode='40001';end if;
 if current_site.reserved_slug is not null and current_site.reserved_slug<>(p_config->>'slug') then raise exception 'published address is reserved' using errcode='22023';end if;
 next_revision:=p_revision+1;
 insert into nucleo.agency_sites(organization_id,draft,revision,published,published_slug,reserved_slug,published_at)
 values(p_org,p_config,next_revision,case when p_publish then p_config else null end,case when p_publish then p_config->>'slug' else null end,case when p_publish then p_config->>'slug' else null end,case when p_publish then clock_timestamp() else null end)
 on conflict(organization_id) do update set draft=excluded.draft,revision=excluded.revision,updated_at=clock_timestamp(),
 published=case when p_publish then excluded.published else agency_sites.published end,
 published_slug=case when p_publish then excluded.published_slug else agency_sites.published_slug end,
 reserved_slug=coalesce(agency_sites.reserved_slug,excluded.reserved_slug),
 published_at=case when p_publish then excluded.published_at else agency_sites.published_at end;
 insert into nucleo.agency_site_events(organization_id,actor_id,event,revision) values(p_org,auth.uid(),case when p_publish then 'published' else 'saved' end,next_revision);
 return public.nucleo_site_snapshot(p_org);
end $$;
create function public.nucleo_site_unpublish(p_org uuid,p_revision bigint)
returns jsonb language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.site_manage(p_org) then raise exception 'site denied' using errcode='42501';end if;
 perform pg_advisory_xact_lock(hashtextextended(p_org::text,29029));
 if not nucleo.site_manage(p_org) then raise exception 'site denied' using errcode='42501';end if;
 update nucleo.agency_sites set published=null,published_slug=null,published_at=null,revision=revision+1,updated_at=clock_timestamp()
 where organization_id=p_org and revision=p_revision and published is not null;
 if not found then raise exception 'stale version' using errcode='40001';end if;
 insert into nucleo.agency_site_events(organization_id,actor_id,event,revision) values(p_org,auth.uid(),'unpublished',p_revision+1);
 return public.nucleo_site_snapshot(p_org);
end $$;
-- Public metadata contains only approved site configuration and the site's
-- own eligible offers. Implicitly extinguishes both if verification is lost.
create function nucleo.site_metadata(p_org uuid,p_config jsonb)
returns jsonb language sql stable security definer set search_path=pg_catalog,nucleo
as $$
 select jsonb_build_object('config',p_config,'organization_id',p_org,
 'regions',(select coalesce(jsonb_agg(x.neighborhood order by x.neighborhood),'[]'::jsonb) from (select distinct neighborhood from nucleo.public_eligible_offers where advertiser_id=p_org and neighborhood is not null) x),
 'categories',(select coalesce(jsonb_agg(x.category order by x.category),'[]'::jsonb) from (select distinct category from nucleo.public_eligible_offers where advertiser_id=p_org) x),
 'hero_photo',(select a.photo_id from nucleo.public_photo_assets a where a.advertiser_id=p_org order by a.photo_rank,a.photo_id limit 1));
$$;
create function public.nucleo_site_public(p_slug text)
returns jsonb language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select nucleo.site_metadata(s.organization_id,s.published) from nucleo.agency_sites s where s.published_slug=p_slug and nucleo.site_is_live(s.organization_id); $$;
create function public.nucleo_site_preview(p_org uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.site_manage(p_org) then raise exception 'site denied' using errcode='42501';end if;
 return (select nucleo.site_metadata(p_org,s.draft) from nucleo.agency_sites s where s.organization_id=p_org);
end $$;
-- The page-size ceiling is for resource usage, not a limit on total inventory.
create function nucleo.site_catalog(p_org uuid,p_filters jsonb,p_page integer)
returns jsonb language sql stable security definer set search_path=pg_catalog,nucleo
as $$
 with scoped as (
 select e.group_id as id,e.title,e.category,e.purpose,e.price_cents,e.neighborhood,e.city,e.bedrooms,e.parking,e.area_m2,e.description,e.released_at,e.listing_id
 from nucleo.public_eligible_offers e
 where e.advertiser_id=p_org and coalesce(p_filters->>'empty','false')<>'true'
 and (coalesce(p_filters->>'purpose','')='' or e.purpose=(p_filters->>'purpose'))
 and (coalesce(p_filters->>'category','')='' or e.category=(p_filters->>'category'))
 and (coalesce(p_filters->>'region','')='' or e.neighborhood=(p_filters->>'region'))
 and (case when p_filters->>'beds' ~ '^\d{1,3}$' then e.bedrooms >= (p_filters->>'beds')::int else true end)
 and (case when p_filters->>'parking' ~ '^\d{1,3}$' then e.parking >= (p_filters->>'parking')::int else true end)
 and (case when p_filters->>'max_price_cents' ~ '^\d{1,15}$' then e.price_cents <= (p_filters->>'max_price_cents')::bigint else true end)
 ), page_rows as (
 select id,title,category,purpose,price_cents,neighborhood,city,bedrooms,parking,area_m2,description,
 (select a.photo_id from nucleo.public_photo_assets a where a.listing_id=scoped.listing_id and a.advertiser_id=p_org order by a.photo_rank,a.photo_id limit 1) as photo_id,released_at
 from scoped order by released_at desc,id,purpose limit 24 offset (greatest(1,least(coalesce(p_page,1),1000000))-1)::bigint*24
 )
 select jsonb_build_object('total',(select count(*) from scoped),'items',(select coalesce(jsonb_agg(to_jsonb(r) order by r.released_at desc,r.id,r.purpose),'[]'::jsonb) from page_rows r));
 $$;
create function public.nucleo_site_public_catalog(p_slug text,p_filters jsonb,p_page integer)
returns jsonb language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select nucleo.site_catalog(s.organization_id,p_filters,p_page) from nucleo.agency_sites s where s.published_slug=p_slug and nucleo.site_is_live(s.organization_id); $$;
create function public.nucleo_site_preview_catalog(p_org uuid,p_filters jsonb,p_page integer)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.site_manage(p_org) then raise exception 'site denied' using errcode='42501';end if;
 return nucleo.site_catalog(p_org,p_filters,p_page);
end $$;
create function public.nucleo_site_claim_ai(p_org uuid)
returns boolean language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.site_manage(p_org) then raise exception 'site denied' using errcode='42501';end if;
 insert into nucleo.agency_site_ai_claims(organization_id,claimed_at) values(p_org,clock_timestamp())
 on conflict(organization_id) do update set claimed_at=excluded.claimed_at where agency_site_ai_claims.claimed_at<clock_timestamp()-interval '1 minute';
 return found;
end $$;
revoke all on function nucleo.site_manage(uuid),nucleo.site_is_live(uuid),nucleo.site_valid(jsonb),nucleo.site_metadata(uuid,jsonb),nucleo.site_catalog(uuid,jsonb,integer) from public,anon,authenticated;
revoke all on function public.nucleo_site_snapshot(uuid),public.nucleo_site_save(uuid,bigint,jsonb,boolean),public.nucleo_site_unpublish(uuid,bigint),public.nucleo_site_preview(uuid),public.nucleo_site_preview_catalog(uuid,jsonb,integer),public.nucleo_site_claim_ai(uuid),public.nucleo_site_public(text),public.nucleo_site_public_catalog(text,jsonb,integer) from public,anon,authenticated;
grant execute on function public.nucleo_site_snapshot(uuid),public.nucleo_site_save(uuid,bigint,jsonb,boolean),public.nucleo_site_unpublish(uuid,bigint),public.nucleo_site_preview(uuid),public.nucleo_site_preview_catalog(uuid,jsonb,integer),public.nucleo_site_claim_ai(uuid) to authenticated;
grant execute on function public.nucleo_site_public(text),public.nucleo_site_public_catalog(text,jsonb,integer) to anon,authenticated;
commit;
