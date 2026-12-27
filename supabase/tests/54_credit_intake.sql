begin;
insert into auth.users(id,email,email_confirmed_at) values
 ('00000000-0000-4000-8000-000000000541','credit-client@example.test',now()),
 ('00000000-0000-4000-8000-000000000542','credit-founder@example.test',now()),
 ('00000000-0000-4000-8000-000000000543','credit-reviewer@example.test',now());
insert into nucleo.platform_owners(user_id) values('00000000-0000-4000-8000-000000000542');
insert into nucleo.platform_reviewers(user_id) values('00000000-0000-4000-8000-000000000543');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000541',true);
select set_config('request.jwt.claim.aal','aal1',true);
select public.nucleo_complete_registration('Credit Customer','consumer',null);
do $$ declare result_id uuid;begin
 begin perform public.nucleo_credit_request('equity','41999999999','Curitiba',50000000,10000000,'Reforma',false);raise exception 'missing consent accepted';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_credit_request('equity','41999999999','Curitiba',50000000,60000000,'Reforma',true);raise exception 'invalid amount accepted';exception when invalid_parameter_value then null;end;
 result_id:=public.nucleo_credit_request('equity','41999999999','Curitiba',50000000,10000000,'Reforma',true);
 perform set_config('nucleo.test.credit_id',result_id::text,true);
 begin perform public.nucleo_credit_request('equity','41999999999','Curitiba',50000000,10000000,'Reforma',true);raise exception 'duplicate request accepted';exception when unique_violation then null;end;
 perform public.nucleo_credit_request('financing','41999999999','Curitiba',60000000,40000000,'Compra',true);
 begin perform public.nucleo_control_credit_queue('all','all','',1);raise exception 'customer data leak';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_control_credit_update(result_id,0,'contacted','','');raise exception 'customer update accepted';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000543',true);
select set_config('request.jwt.claim.aal','aal2',true);
do $$ begin
 begin perform public.nucleo_control_credit_queue('all','all','',1);raise exception 'reviewer data leak';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000542',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$ begin
 begin perform public.nucleo_control_credit_queue('all','all','',1);raise exception 'founder AAL1 data leak';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.aal','aal2',true);
do $$ declare result_id uuid:=current_setting('nucleo.test.credit_id')::uuid;d jsonb;begin
 d:=public.nucleo_control_credit_queue('equity','new','Curitiba',1);
 if (d->>'total')::int<>1 or d->'items'->0->>'id'<>result_id::text then raise exception 'missing equity request';end if;
 if (public.nucleo_control_credit_queue('financing','active','',1)->>'total')::int<>1 then raise exception 'missing financing request';end if;
 if not public.nucleo_control_credit_update(result_id,0,'contacted','Consultor','Teste') then raise exception 'update failed';end if;
 if public.nucleo_control_credit_update(result_id,0,'archived','','') then raise exception 'stale change accepted';end if;
 if (public.nucleo_control_credit_queue('equity','contacted','',1)->>'total')::int<>1 then raise exception 'status update missing';end if;
end $$;
reset role;
do $$ begin
 if has_function_privilege('anon','public.nucleo_credit_request(text,text,text,bigint,bigint,text,boolean)','execute') or has_table_privilege('authenticated','nucleo.credit_requests','SELECT') then raise exception 'private permission leak';end if;
 if not exists(select 1 from nucleo.credit_requests c where c.id=current_setting('nucleo.test.credit_id')::uuid and c.consent_version='credit-contact-v1' and c.consent_at is not null) then raise exception 'consent missing';end if;
end $$;
rollback;
select 'PASS: private credit intake, consent, scoped queue and revision' result;
