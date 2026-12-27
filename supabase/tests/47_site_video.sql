begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000471','video-a@example.test',now()),
('00000000-0000-4000-8000-000000000472','video-b@example.test',now()),
('00000000-0000-4000-8000-000000000473','video-review@example.test',now());
insert into nucleo.platform_reviewers(user_id) values('00000000-0000-4000-8000-000000000473');
set local role authenticated;
select set_config('request.jwt.claim.aal','aal1',true);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000471',true);
do $$ declare org uuid;v uuid;begin
 perform public.nucleo_complete_registration('Video Owner','company','Video Agency A');
 select id into org from nucleo.organizations;
 perform set_config('nucleo.test.video_org',org::text,true);
 v:=public.nucleo_submit_verification(org,'12345-J','PR','12345678000190');
 perform set_config('nucleo.test.video_verification',v::text,true);
 perform public.nucleo_site_save(org,0,'{"slug":"video-agency-a","model":"panorama","brand":"Video Agency A","title":"Find your home","subtitle":"Explore our properties","accent":""}',false);
 if not public.nucleo_site_video_claim(org,1) then raise exception 'first upload claimed incorrectly';end if;
 if public.nucleo_site_video_claim(org,1) then raise exception 'video upload rate limit bypassed';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000472',true);
do $$ declare org uuid;begin
 perform public.nucleo_complete_registration('Other Owner','company','Video Agency B');
 select id into org from nucleo.organizations;
 perform set_config('nucleo.test.video_other',org::text,true);
 begin perform public.nucleo_site_video_set(current_setting('nucleo.test.video_org')::uuid,1,null);raise exception 'cross-tenant edit';exception when insufficient_privilege then null;end;
end $$;
reset role;
insert into storage.objects(bucket_id,name) values
('nucleo-site-videos',current_setting('nucleo.test.video_org')||'/00000000-0000-4000-8000-000000000475.mp4'),
('nucleo-site-videos',current_setting('nucleo.test.video_other')||'/00000000-0000-4000-8000-000000000476.mp4'),
('nucleo-site-videos',current_setting('nucleo.test.video_org')||'/00000000-0000-4000-8000-000000000477.mp4');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000473',true);
select set_config('request.jwt.claim.aal','aal2',true);
select public.nucleo_review_verification(current_setting('nucleo.test.video_verification')::uuid,'verified','Fixture source','Test only');
select set_config('request.jwt.claim.aal','aal1',true);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000471',true);
do $$ declare org uuid:=current_setting('nucleo.test.video_org')::uuid;
 video uuid:='00000000-0000-4000-8000-000000000475';
 replacement uuid:='00000000-0000-4000-8000-000000000477';
 cfg jsonb:='{"slug":"video-agency-a","model":"panorama","brand":"Video Agency A","title":"Find your home","subtitle":"Explore our properties","accent":""}';
begin
 begin perform public.nucleo_site_video_set(org,1,'00000000-0000-4000-8000-000000000476');raise exception 'foreign video accepted';exception when insufficient_privilege then null;end;
 if public.nucleo_site_video_set(org,1,video)->>'draft_video_id' is distinct from video::text then raise exception 'video draft missing';end if;
 if public.nucleo_site_preview(org)->>'video_id' is distinct from video::text then raise exception 'preview video missing';end if;
 if public.nucleo_site_public('video-agency-a') is not null then raise exception 'draft site exposed';end if;
 if public.nucleo_site_video_draft_path(video) is distinct from (org::text||'/'||video::text||'.mp4') then raise exception 'draft path missing';end if;
 perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000472',true);
 if public.nucleo_site_video_draft_path(video) is not null then raise exception 'foreign draft path accessible';end if;
 perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000471',true);
 perform public.nucleo_site_save(org,2,cfg,true);
 if public.nucleo_site_public('video-agency-a')->>'video_id' is distinct from video::text then raise exception 'published video missing';end if;
 perform public.nucleo_site_video_set(org,3,replacement);
 if public.nucleo_site_public('video-agency-a')->>'video_id' is distinct from video::text then raise exception 'draft replacement leaked';end if;
 perform public.nucleo_site_save(org,4,cfg,true);
 if public.nucleo_site_public('video-agency-a')->>'video_id' is distinct from replacement::text then raise exception 'replacement publication missing';end if;
 perform public.nucleo_site_video_set(org,5,null);
 if public.nucleo_site_public('video-agency-a')->>'video_id' is distinct from replacement::text then raise exception 'draft removal leaked';end if;
 perform public.nucleo_site_save(org,6,cfg,true);
 if public.nucleo_site_public('video-agency-a')->>'video_id' is not null then raise exception 'public video removal failed';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000472',true);
do $$ begin
 if public.nucleo_site_video_draft_path('00000000-0000-4000-8000-000000000475') is not null then raise exception 'private video accessible';end if;
end $$;
reset role;
do $$ begin
 if has_function_privilege('anon','public.nucleo_site_video_set(uuid,bigint,uuid)','execute') or has_function_privilege('authenticated','public.nucleo_site_video_public_path(uuid)','execute') then raise exception 'video RPC improperly granted';end if;
end $$;
rollback;
select 'PASS: video tenant isolation, publication revisions, removal and private uploads' result;
