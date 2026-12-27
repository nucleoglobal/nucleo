begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000421','archive-client@example.test',now()),
('00000000-0000-4000-8000-000000000422','archive-founder@example.test',now());
insert into nucleo.platform_owners(user_id) values('00000000-0000-4000-8000-000000000422');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000421',true);
select set_config('request.jwt.claim.aal','aal1',true);
select public.nucleo_complete_registration('Archive Client','consumer',null);
do $$ declare r jsonb; vid uuid;begin
 r:=public.nucleo_valuation_create_v2(null,'apartment','sale','Curitiba','PR','Água Verde',100,2,1,null,true,'41999999999','{}');
 vid:=(r->>'id')::uuid;
 perform set_config('nucleo.test.archive_id',vid::text,true);
 begin perform public.nucleo_control_valuation_archive(vid,true);raise exception 'client archived record';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000422',true);
do $$ begin
 begin perform public.nucleo_control_valuation_archive(current_setting('nucleo.test.archive_id')::uuid,true);raise exception 'founder without MFA archived';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.aal','aal2',true);
do $$ declare vid uuid:=current_setting('nucleo.test.archive_id')::uuid;begin
 if not public.nucleo_control_valuation_archive(vid,true) then raise exception 'archive failed';end if;
 if (public.nucleo_control_valuation_queue_v3(1,'Archive Client',false)->>'matched')::int<>0 or (public.nucleo_control_valuation_queue_v3(1,'Archive Client',true)->>'matched')::int<>1 then raise exception 'archive not removed from active queue';end if;
 if not public.nucleo_control_valuation_archive(vid,true) then raise exception 'idempotent archive failed';end if;
 if not public.nucleo_control_valuation_archive(vid,false) then raise exception 'restore failed';end if;
 if (public.nucleo_control_valuation_queue_v3(1,'Archive Client',false)->>'matched')::int<>1 then raise exception 'restore not visible';end if;
 if not public.nucleo_control_valuation_archive(vid,true) then raise exception 'second archive failed';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000421',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$ begin
 if jsonb_array_length(public.nucleo_valuation_history(null))<>1 then raise exception 'archive removed customer history';end if;
end $$;
select public.nucleo_valuation_revoke(current_setting('nucleo.test.archive_id')::uuid);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000422',true);
select set_config('request.jwt.claim.aal','aal2',true);
do $$ begin
 if (public.nucleo_control_valuation_queue_v3(1,'Archive Client',true)->>'matched')::int<>0 or public.nucleo_control_valuation_archive(current_setting('nucleo.test.archive_id')::uuid,false) then raise exception 'revoked contact restored';end if;
end $$;
reset role;
do $$ begin
 if (select count(*) from nucleo.valuation_archive_events where valuation_id=current_setting('nucleo.test.archive_id')::uuid)<>3 then raise exception 'archive audit missing';end if;
end $$;
rollback;
select 'PASS: founder MFA, archive, restore, idempotence, preservation and revocation' result;
