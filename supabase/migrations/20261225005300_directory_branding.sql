begin;
-- Reuse only branding already published by the verified organization.
-- No draft configuration, storage paths or personal photos are exposed.
create function public.nucleo_directory_logos(p_orgs uuid[])
returns table(organization_id uuid,logo_id uuid)
language sql stable security definer set search_path=pg_catalog,nucleo as $$
 select s.organization_id,s.published_logo_id
 from nucleo.agency_sites s
 where cardinality(p_orgs) between 1 and 24
 and s.organization_id=any(p_orgs)
 and s.published is not null and s.published_logo_id is not null
 and nucleo.reputation_org_public(s.organization_id)
 and nucleo.site_is_live(s.organization_id);
$$;
revoke all on function public.nucleo_directory_logos(uuid[]) from public,anon,authenticated;
grant execute on function public.nucleo_directory_logos(uuid[]) to anon,authenticated;
commit;
