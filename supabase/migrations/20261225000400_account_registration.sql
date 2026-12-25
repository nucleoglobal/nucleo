-- Public API only exposes two narrowly scoped procedures, never the private schema.
begin;
create table nucleo.account_registrations (
  user_id uuid primary key references auth.users(id) on delete cascade,
  account_kind text not null check (account_kind in ('consumer','independent','company')),
  initial_org_id uuid references nucleo.organizations(id),
  created_at timestamptz not null default now(),
  check ((account_kind = 'consumer') = (initial_org_id is null))
);
alter table nucleo.account_registrations enable row level security;
revoke all on nucleo.account_registrations from public, anon, authenticated;

create function public.nucleo_my_registration()
returns jsonb language sql stable security definer
set search_path = pg_catalog, nucleo
as $$
  select jsonb_build_object('kind', r.account_kind, 'name', p.display_name)
  from nucleo.account_registrations r join nucleo.profiles p on p.user_id = r.user_id
  where r.user_id = auth.uid();
$$;

create function public.nucleo_complete_registration(p_name text, p_kind text, p_org_name text default null)
returns jsonb language plpgsql security definer
set search_path = pg_catalog, nucleo
as $$
declare
  subject uuid := auth.uid();
  org uuid;
begin
  if subject is null then raise exception 'authentication required' using errcode = '28000'; end if;
  if p_kind is null or p_kind not in ('consumer','independent','company')
      or p_name is null or char_length(btrim(p_name)) not between 2 and 120
      or (p_kind = 'company' and (p_org_name is null or char_length(btrim(p_org_name)) not between 2 and 160))
  then raise exception 'invalid registration' using errcode = '22023'; end if;
  -- Serialize retries/concurrent requests for this subject only.
  perform pg_advisory_xact_lock(hashtextextended(subject::text, 741));
  if exists (select 1 from nucleo.account_registrations where user_id = subject) then
    return public.nucleo_my_registration();
  end if;
  insert into nucleo.profiles(user_id, display_name) values (subject, btrim(p_name))
  on conflict (user_id) do update set display_name = excluded.display_name;
  if p_kind <> 'consumer' then
    org := nucleo.create_organization(case when p_kind = 'company' then btrim(p_org_name) else btrim(p_name) end, p_kind);
  end if;
  insert into nucleo.account_registrations(user_id, account_kind, initial_org_id) values (subject, p_kind, org);
  return public.nucleo_my_registration();
end;
$$;
revoke all on function public.nucleo_my_registration() from public, anon, authenticated;
revoke all on function public.nucleo_complete_registration(text,text,text) from public, anon, authenticated;
grant execute on function public.nucleo_my_registration() to authenticated;
grant execute on function public.nucleo_complete_registration(text,text,text) to authenticated;
commit;
