begin;
-- Pending claims never reserve third-party domains. Only a server-confirmed
-- DNS challenge creates the unique routing binding.
create table nucleo.agency_site_domains(
 organization_id uuid primary key references nucleo.organizations(id),
 hostname text not null,
 challenge uuid not null default gen_random_uuid(),
 verified_at timestamptz,
 last_check_at timestamptz,
 check (char_length(hostname) between 4 and 253),
 check(hostname=lower(hostname))
);
create unique index agency_site_domains_verified_host on nucleo.agency_site_domains(hostname) where verified_at is not null;
alter table nucleo.agency_site_domains enable row level security;
revoke all on nucleo.agency_site_domains from public,anon,authenticated,service_role;

create function nucleo.site_domain_valid(p_host text)
returns boolean language sql immutable set search_path=pg_catalog
as $$ select coalesce(char_length(p_host) between 4 and 232
 and p_host !~ '[^a-z0-9.-]'
 and p_host ~ '^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?(\.[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?)+$'
 and p_host ~ '\.[a-z][a-z0-9-]*$'
 and p_host !~ '(^|\.)(localhost|local|internal|test|example|invalid|onion|arpa)$',false); $$;

create function public.nucleo_site_domain_snapshot(p_org uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.site_manage(p_org) then raise exception 'domain denied' using errcode='42501'; end if;
 return (select jsonb_build_object('hostname',d.hostname,'challenge',d.challenge,'verified_at',d.verified_at) from nucleo.agency_site_domains d where d.organization_id=p_org);
end $$;

create function public.nucleo_site_domain_connect(p_org uuid,p_host text)
returns jsonb language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.site_manage(p_org) then raise exception 'domain denied' using errcode='42501';end if;
 if not nucleo.site_domain_valid(p_host) then raise exception 'invalid hostname' using errcode='22023';end if;
 perform pg_advisory_xact_lock(hashtextextended(p_org::text,30030));
 if not nucleo.site_manage(p_org) then raise exception 'domain denied' using errcode='42501';end if;
 if exists(select 1 from nucleo.agency_site_domains d where d.hostname=p_host and d.verified_at is not null and d.organization_id<>p_org) then raise exception 'domain already connected' using errcode='23505';end if;
 insert into nucleo.agency_site_domains(organization_id,hostname) values(p_org,p_host)
 on conflict(organization_id) do update set hostname=excluded.hostname,challenge=excluded.challenge,verified_at=null,last_check_at=null
 where agency_site_domains.hostname<>excluded.hostname;
 return public.nucleo_site_domain_snapshot(p_org);
end $$;

create function public.nucleo_site_domain_claim_check(p_org uuid)
returns jsonb language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.site_manage(p_org) then raise exception 'domain denied' using errcode='42501';end if;
 update nucleo.agency_site_domains set last_check_at=clock_timestamp()
 where organization_id=p_org and (last_check_at is null or last_check_at<clock_timestamp()-interval '1 minute');
 if not found then return null;end if;
 return public.nucleo_site_domain_snapshot(p_org);
end $$;

-- The authenticated browser cannot mark its own domain verified.
-- This function is restricted to the server credential used after DNS lookup.
create function public.nucleo_site_domain_verified(p_org uuid,p_actor uuid,p_host text,p_challenge uuid)
returns boolean language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin
 perform pg_advisory_xact_lock(hashtextextended(p_org::text,30030));
 if not exists(select 1 from nucleo.organizations o join nucleo.organization_memberships m on m.organization_id=o.id
 where o.id=p_org and o.state in ('pending','active') and m.user_id=p_actor and m.state='active' and
 (m.role_key='owner' or (m.role_key='administrator' and exists(select 1 from nucleo.integration_access a where a.organization_id=p_org and a.member_id=m.id)))) then
 raise exception 'domain denied' using errcode='42501';end if;
 update nucleo.agency_site_domains set verified_at=clock_timestamp()
 where organization_id=p_org and hostname=p_host and challenge=p_challenge and last_check_at>clock_timestamp()-interval '2 minutes';
 return found;
end $$;

create function public.nucleo_site_domain_disconnect(p_org uuid)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.site_manage(p_org) then raise exception 'domain denied' using errcode='42501';end if;
 perform pg_advisory_xact_lock(hashtextextended(p_org::text,30030));
 if not nucleo.site_manage(p_org) then raise exception 'domain denied' using errcode='42501';end if;
 delete from nucleo.agency_site_domains where organization_id=p_org;
end $$;

-- Anonymous routing sees only a verified, currently published and eligible site.
create function public.nucleo_site_domain_resolve(p_host text)
returns jsonb language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select jsonb_build_object('slug',s.published_slug,'organization_id',d.organization_id)
 from nucleo.agency_site_domains d join nucleo.agency_sites s on s.organization_id=d.organization_id
 where d.hostname=p_host and d.verified_at is not null and s.published_slug is not null and nucleo.site_is_live(d.organization_id); $$;

revoke all on function nucleo.site_domain_valid(text),public.nucleo_site_domain_snapshot(uuid),public.nucleo_site_domain_connect(uuid,text),public.nucleo_site_domain_claim_check(uuid),public.nucleo_site_domain_verified(uuid,uuid,text,uuid),public.nucleo_site_domain_disconnect(uuid),public.nucleo_site_domain_resolve(text) from public,anon,authenticated,service_role;
grant execute on function public.nucleo_site_domain_snapshot(uuid),public.nucleo_site_domain_connect(uuid,text),public.nucleo_site_domain_claim_check(uuid),public.nucleo_site_domain_disconnect(uuid) to authenticated;
grant execute on function public.nucleo_site_domain_verified(uuid,uuid,text,uuid) to service_role;
grant execute on function public.nucleo_site_domain_resolve(text) to anon,authenticated;
commit;
