begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000481','institutional-a@example.test',now()),
('00000000-0000-4000-8000-000000000482','institutional-b@example.test',now()),
('00000000-0000-4000-8000-000000000483','institutional-review@example.test',now());
insert into nucleo.platform_reviewers(user_id) values('00000000-0000-4000-8000-000000000483');
set local role authenticated;
select set_config('request.jwt.claim.aal','aal1',true);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000481',true);
do $$ declare org uuid;v uuid;begin
 perform public.nucleo_complete_registration('Institutional Owner','company','Institutional Agency A');
 select id into org from nucleo.organizations;
 perform set_config('nucleo.test.institutional_org',org::text,true);
 v:=public.nucleo_submit_verification(org,'12345-J','PR','12345678000190');
 perform set_config('nucleo.test.institutional_verification',v::text,true);
 perform public.nucleo_site_save(org,0,'{"slug":"institutional-agency-a","model":"panorama","brand":"Institutional Agency A","title":"Find your home","subtitle":"Explore our properties","accent":""}',false);
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000482',true);
do $$ declare org uuid;begin
 perform public.nucleo_complete_registration('Other Owner','company','Institutional Agency B');
 select id into org from nucleo.organizations;
 perform set_config('nucleo.test.institutional_other',org::text,true);
 begin perform public.nucleo_site_save(current_setting('nucleo.test.institutional_org')::uuid,1,'{}'::jsonb,false);raise exception 'cross-tenant edit';exception when insufficient_privilege then null;end;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000483',true);
select set_config('request.jwt.claim.aal','aal2',true);
select public.nucleo_review_verification(current_setting('nucleo.test.institutional_verification')::uuid,'verified','Fixture source','Test only');
select set_config('request.jwt.claim.aal','aal1',true);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000481',true);
do $$ declare org uuid:=current_setting('nucleo.test.institutional_org')::uuid;
 cfg jsonb:=public.nucleo_site_snapshot(org)->'draft';
 contact jsonb:='{"name":"Example","phone":"(41) 3333-3333","whatsapp":"(41) 99999-9999","email":"team@example.test","street":"Rua Exemplo","number":"123","complement":"","neighborhood":"","city":"Curitiba","uf":"PR","cep":"80000-000","creci":"12345-J","cnpj":"12.345.678/0001-90","instagram":"example","facebook":"example","hours":"Seg. a sex."}';
begin
 perform public.nucleo_site_save(org,1,cfg,true);
 perform public.nucleo_site_save(org,2,cfg||jsonb_build_object('institutional',contact),false);
 if public.nucleo_site_public('institutional-agency-a')->'config' ? 'institutional' then raise exception 'private draft exposed';end if;
 if public.nucleo_site_preview(org)->'config'->'institutional' is distinct from contact then raise exception 'private preview missing';end if;
 begin perform public.nucleo_site_save(org,3,cfg||jsonb_build_object('institutional',contact||'{"private_notes":"secret"}'::jsonb),false);raise exception 'invalid config accepted';exception when invalid_parameter_value then null;end;
 perform public.nucleo_site_save(org,3,cfg||jsonb_build_object('institutional',contact),true);
 if public.nucleo_site_public('institutional-agency-a')->'config'->'institutional' is distinct from contact then raise exception 'published contact missing';end if;
 perform public.nucleo_site_save(org,4,cfg,false);
 if not (public.nucleo_site_public('institutional-agency-a')->'config' ? 'institutional') then raise exception 'draft removal changed publication';end if;
end $$;
reset role;
set local role anon;
do $$ begin
 if public.nucleo_site_public('institutional-agency-a')->'config'->'institutional'->>'phone' is distinct from '(41) 3333-3333' then raise exception 'anonymous public read missing';end if;
 if has_function_privilege(current_user,'public.nucleo_site_save(uuid,bigint,jsonb,boolean)','execute') then raise exception 'anonymous write permitted';end if;
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000481',true);
do $$ declare org uuid:=current_setting('nucleo.test.institutional_org')::uuid; begin
 perform public.nucleo_site_save(org,5,public.nucleo_site_snapshot(org)->'draft',true);
 if public.nucleo_site_public('institutional-agency-a')->'config' ? 'institutional' then raise exception 'public removal not applied';end if;
end $$;
reset role;
rollback;
select 'PASS: institutional validation, tenant isolation, draft privacy and publication' result;
