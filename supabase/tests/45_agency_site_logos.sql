begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000451','logo-a@example.test',now()),
('00000000-0000-4000-8000-000000000452','logo-b@example.test',now()),
('00000000-0000-4000-8000-000000000453','logo-review@example.test',now());
insert into nucleo.platform_reviewers(user_id) values('00000000-0000-4000-8000-000000000453');
set local role authenticated;
select set_config('request.jwt.claim.aal','aal1',true);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000451',true);
do $$ declare org uuid;v uuid;begin
 perform public.nucleo_complete_registration('Logo Owner','company','Logo Agency A');
 select id into org from nucleo.organizations;
 perform set_config('nucleo.test.logo_org',org::text,true);
 v:=public.nucleo_submit_verification(org,'12345-J','PR','12345678000190');
 perform set_config('nucleo.test.logo_verification',v::text,true);
 perform public.nucleo_site_save(org,0,'{"slug":"logo-agency-a","model":"signature","brand":"Logo Agency A","title":"Find your home","subtitle":"Explore our properties","accent":""}',false);
 if not public.nucleo_site_logo_claim(org,1) then raise exception 'first upload claimed incorrectly';end if;
 if public.nucleo_site_logo_claim(org,1) then raise exception 'logo upload rate limit bypassed';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000452',true);
do $$ declare org uuid;begin
 perform public.nucleo_complete_registration('Other Owner','company','Logo Agency B');
 select id into org from nucleo.organizations;
 perform set_config('nucleo.test.logo_other',org::text,true);
 begin perform public.nucleo_site_logo_set(current_setting('nucleo.test.logo_org')::uuid,1,null);raise exception 'cross-tenant edit';exception when insufficient_privilege then null;end;
end $$;
reset role;
insert into storage.objects(bucket_id,name) values
('nucleo-site-logos',current_setting('nucleo.test.logo_org')||'/00000000-0000-4000-8000-000000000455.webp'),
('nucleo-site-logos',current_setting('nucleo.test.logo_other')||'/00000000-0000-4000-8000-000000000456.webp'),
('nucleo-site-logos',current_setting('nucleo.test.logo_org')||'/00000000-0000-4000-8000-000000000457.webp');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000453',true);
select set_config('request.jwt.claim.aal','aal2',true);
select public.nucleo_review_verification(current_setting('nucleo.test.logo_verification')::uuid,'verified','Fixture source','Test only');
select set_config('request.jwt.claim.aal','aal1',true);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000451',true);
do $$ declare org uuid:=current_setting('nucleo.test.logo_org')::uuid;
 logo uuid:='00000000-0000-4000-8000-000000000455';
 replacement uuid:='00000000-0000-4000-8000-000000000457';
 cfg jsonb:='{"slug":"logo-agency-a","model":"signature","brand":"Logo Agency A","title":"Find your home","subtitle":"Explore our properties","accent":""}';
begin
 begin perform public.nucleo_site_logo_set(org,1,'00000000-0000-4000-8000-000000000456');raise exception 'foreign logo accepted';exception when insufficient_privilege then null;end;
 if public.nucleo_site_logo_set(org,1,logo)->>'draft_logo_id' is distinct from logo::text then raise exception 'logo draft missing';end if;
 if public.nucleo_site_preview(org)->>'logo_id' is distinct from logo::text then raise exception 'preview logo missing';end if;
 if public.nucleo_site_public('logo-agency-a') is not null then raise exception 'draft site exposed';end if;
 if exists(select 1 from public.nucleo_directory_logos(array[org])) then raise exception 'directory exposed draft logo';end if;
 if public.nucleo_site_logo_draft_path(logo) is distinct from (org::text||'/'||logo::text||'.webp') then raise exception 'draft path missing';end if;
 perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000452',true);
 if public.nucleo_site_logo_draft_path(logo) is not null then raise exception 'foreign draft path accessible';end if;
 perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000451',true);
 perform public.nucleo_site_save(org,2,cfg,true);
 if public.nucleo_site_public('logo-agency-a')->>'logo_id' is distinct from logo::text then raise exception 'published logo missing';end if;
 if not exists(select 1 from public.nucleo_directory_logos(array[org]) d where d.logo_id=logo) then raise exception 'directory published logo missing';end if;
 perform public.nucleo_site_logo_set(org,3,replacement);
 if public.nucleo_site_public('logo-agency-a')->>'logo_id' is distinct from logo::text then raise exception 'draft replacement leaked';end if;
 if not exists(select 1 from public.nucleo_directory_logos(array[org]) d where d.logo_id=logo) then raise exception 'directory draft replacement leaked';end if;
 perform public.nucleo_site_save(org,4,cfg,true);
 if public.nucleo_site_public('logo-agency-a')->>'logo_id' is distinct from replacement::text then raise exception 'replacement publication missing';end if;
 perform public.nucleo_site_logo_set(org,5,null);
 if public.nucleo_site_public('logo-agency-a')->>'logo_id' is distinct from replacement::text then raise exception 'draft removal leaked';end if;
 perform public.nucleo_site_save(org,6,cfg,true);
 if public.nucleo_site_public('logo-agency-a')->>'logo_id' is not null then raise exception 'public logo removal failed';end if;
 if exists(select 1 from public.nucleo_directory_logos(array[org])) then raise exception 'removed directory logo still visible';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000452',true);
do $$ begin
 if public.nucleo_site_logo_draft_path('00000000-0000-4000-8000-000000000455') is not null then raise exception 'private logo accessible';end if;
end $$;
reset role;
do $$ begin
 if has_function_privilege('anon','public.nucleo_site_logo_set(uuid,bigint,uuid)','execute') or has_function_privilege('authenticated','public.nucleo_site_logo_public_path(uuid)','execute') then raise exception 'logo RPC improperly granted';end if;
end $$;
rollback;
select 'PASS: logo tenant isolation, publication revisions, removal and private uploads' result;
