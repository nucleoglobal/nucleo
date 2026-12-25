-- Data and state changes are rolled back; run against disposable DB.
begin;
insert into auth.users (id,email) values
 ('00000000-0000-4000-8000-000000000001','owner-a@example.invalid'),
 ('00000000-0000-4000-8000-000000000002','owner-b@example.invalid'),
 ('00000000-0000-4000-8000-000000000003','agent-a@example.invalid');

insert into nucleo.profiles (user_id, display_name) values
 ('00000000-0000-4000-8000-000000000001','Owner A'),
 ('00000000-0000-4000-8000-000000000002','Owner B'),
 ('00000000-0000-4000-8000-000000000003','Agent A');
insert into nucleo.organizations (id,public_name,kind,state,created_by) values
 ('10000000-0000-4000-8000-000000000001','Agencia A','company','active','00000000-0000-4000-8000-000000000001'),
 ('10000000-0000-4000-8000-000000000002','Agencia B','company','active','00000000-0000-4000-8000-000000000002');
insert into nucleo.organization_memberships (organization_id,user_id,role_key) values
 ('10000000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000001','owner'),
 ('10000000-0000-4000-8000-000000000002','00000000-0000-4000-8000-000000000002','owner'),
 ('10000000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000003','agent');

set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
do $$
declare new_id uuid;
begin
  if (select count(*) from nucleo.organizations) <> 1 then raise exception 'owner A organization isolation failed'; end if;
  if (select count(*) from nucleo.organization_memberships) <> 2 then raise exception 'owner A team isolation failed'; end if;
  if (select count(*) from nucleo.profiles) <> 1 then raise exception 'profile isolation failed'; end if;
  if nucleo.is_active_member('10000000-0000-4000-8000-000000000002') then raise exception 'cross-tenant membership allowed'; end if;
  begin
    insert into nucleo.organization_memberships(organization_id,user_id,role_key)
    values ('10000000-0000-4000-8000-000000000002','00000000-0000-4000-8000-000000000001','owner');
    raise exception 'direct membership privilege escalation allowed';
  exception when insufficient_privilege then null;
  end;
  begin
    update nucleo.organizations set state='active' where id='10000000-0000-4000-8000-000000000001';
    raise exception 'direct organization state change allowed';
  exception when insufficient_privilege then null;
  end;
  update nucleo.profiles set display_name='Owner A changed' where user_id='00000000-0000-4000-8000-000000000001';
  if not exists (select 1 from nucleo.profiles where display_name='Owner A changed') then raise exception 'self profile update failed'; end if;
  new_id := nucleo.create_organization('New independent','independent');
  if not exists (select 1 from nucleo.organizations where id=new_id and state='pending') then raise exception 'onboarding is not pending'; end if;
  if not exists (select 1 from nucleo.organization_memberships where organization_id=new_id and role_key='owner' and user_id=auth.uid()) then raise exception 'owner bootstrap failed'; end if;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000002',true);
do $$
begin
  if (select count(*) from nucleo.organizations) <> 1 then raise exception 'owner B isolation failed'; end if;
  if (select count(*) from nucleo.organization_memberships) <> 1 then raise exception 'owner B membership isolation failed'; end if;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000003',true);
do $$
begin
  if (select count(*) from nucleo.organizations) <> 1 then raise exception 'agent A organization missing'; end if;
  if (select count(*) from nucleo.organization_memberships) <> 1 then raise exception 'agent A can read other members'; end if;
  if nucleo.can_read_team('10000000-0000-4000-8000-000000000001') then raise exception 'agent can read team'; end if;
end $$;

reset role;
update nucleo.organization_memberships set state='revoked',revoked_at=now()
 where user_id='00000000-0000-4000-8000-000000000003';
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000003',true);
do $$
begin
  if (select count(*) from nucleo.organizations) <> 0 then raise exception 'revocation failed'; end if;
  if (select count(*) from nucleo.organization_memberships) <> 0 then raise exception 'revoked membership still visible'; end if;
end $$;

reset role;
set local role anon;
do $$
begin
  begin
    perform 1 from nucleo.organizations;
    raise exception 'anonymous private data read allowed';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;
rollback;
select 'PASS: tenant isolation, bootstrap, direct writes, revocation and anonymous access' as result;
