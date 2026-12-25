begin;
insert into auth.users(id,email,email_confirmed_at) values
 ('00000000-0000-4000-8000-000000000091','founder@example.test',now()),
 ('00000000-0000-4000-8000-000000000092','reviewer@example.test',now()),
 ('00000000-0000-4000-8000-000000000093','agency@example.test',now());
insert into nucleo.platform_owners(user_id) values('00000000-0000-4000-8000-000000000091');
insert into nucleo.platform_reviewers(user_id) values('00000000-0000-4000-8000-000000000092');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000091',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$
begin
 if public.nucleo_control_identity()->>'role'<>'founder' then raise exception 'founder role missing';end if;
 begin perform public.nucleo_control_overview();raise exception 'AAL1 founder dashboard allowed';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_review_dashboard();raise exception 'AAL1 reviewer dashboard allowed';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_complete_registration('Founder','consumer',null);raise exception 'staff registered portal profile';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.aal','aal2',true);
do $$ begin
 if public.nucleo_control_overview()->'counts' is null then raise exception 'founder dashboard missing';end if;
 if public.nucleo_review_dashboard()->'credentials' is null then raise exception 'founder review missing';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000092',true);
do $$ begin
 if public.nucleo_control_identity()->>'role'<>'reviewer' then raise exception 'reviewer role missing';end if;
 perform public.nucleo_review_dashboard();
 begin perform public.nucleo_control_overview();raise exception 'reviewer gained founder dashboard';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000093',true);
do $$ begin
 perform public.nucleo_complete_registration('Agency','company','Agency');
 if public.nucleo_control_identity()->>'role' is not null then raise exception 'agency promoted to platform';end if;
 begin perform public.nucleo_control_overview();raise exception 'agency read platform overview';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_review_dashboard();raise exception 'agency read review dashboard';exception when insufficient_privilege then null;end;
end $$;
reset role;
update nucleo.platform_owners set enabled=false where user_id='00000000-0000-4000-8000-000000000091';
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000091',true);
do $$ begin
 if public.nucleo_control_identity()->>'role' is not null then raise exception 'revoked admin remained active';end if;
 begin perform public.nucleo_control_overview();raise exception 'revoked founder dashboard allowed';exception when insufficient_privilege then null;end;
end $$;
reset role;
set local role anon;
do $$ begin if has_function_privilege(current_user,'public.nucleo_control_identity()','EXECUTE') or has_function_privilege(current_user,'public.nucleo_control_overview()','EXECUTE') then raise exception 'anonymous control access';end if;end $$;
reset role;
rollback;
select 'PASS: separate control identity, AAL2 requirement, founder/reviewer scope and revocation' as result;
