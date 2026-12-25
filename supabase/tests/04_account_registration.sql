begin;
insert into auth.users (id,email) values
 ('00000000-0000-4000-8000-000000000031','account-a@example.test'),
 ('00000000-0000-4000-8000-000000000032','account-b@example.test');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000031',true);
do $$
declare r jsonb;
begin
 r := public.nucleo_complete_registration('Agência teste','company','Agência teste');
 if r->>'kind' <> 'company' then raise exception 'registration failed'; end if;
 r := public.nucleo_complete_registration('Outro nome','independent',null);
 if r->>'kind' <> 'company' then raise exception 'retry changed account kind'; end if;
 if (select count(*) from nucleo.organizations) <> 1 then raise exception 'duplicate organization'; end if;
 if exists (select 1 from nucleo.organizations where state<>'pending') then raise exception 'unexpected credential activation'; end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000032',true);
do $$
begin
 if public.nucleo_my_registration() is not null then raise exception 'registration leak'; end if;
 if (select count(*) from nucleo.organizations)<>0 then raise exception 'organization leak'; end if;
 perform public.nucleo_complete_registration('Comprador teste','consumer',null);
 if (select count(*) from nucleo.organizations)<>0 then raise exception 'consumer generated organization'; end if;
end $$;
reset role;
set local role anon;
do $$
begin
 if has_function_privilege(current_user,'public.nucleo_complete_registration(text,text,text)','EXECUTE') or has_function_privilege(current_user,'public.nucleo_my_registration()','EXECUTE') then raise exception 'anonymous registration access'; end if;
end $$;
reset role;
rollback;
select 'PASS: registration idempotence, pending professionals, consumer isolation and anonymous denial' as result;
