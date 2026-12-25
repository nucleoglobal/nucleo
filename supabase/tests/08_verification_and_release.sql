begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000071','owner-a@example.test',now()),
('00000000-0000-4000-8000-000000000072','owner-b@example.test',now()),
('00000000-0000-4000-8000-000000000073','reviewer@example.test',now()),
('00000000-0000-4000-8000-000000000074','agent@example.test',now());
insert into nucleo.platform_reviewers(user_id) values('00000000-0000-4000-8000-000000000073');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000071',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$
declare org uuid; listing uuid; v uuid;
begin
 perform public.nucleo_complete_registration('Owner A','company','Agency A');
 select id into org from nucleo.organizations;
 listing:=public.nucleo_panel_create_draft(org,'apartment','sale','Test A',100000);
 perform public.nucleo_save_listing_intake(listing,0,'{"street":"Rua Teste","street_number":"123","complement":"Apto 1","neighborhood":"Centro","city":"Curitiba","uf":"PR"}');
 begin perform public.nucleo_request_release(listing);raise exception 'unverified release';exception when insufficient_privilege then null;end;
 v:=public.nucleo_submit_verification(org,'12345-J','PR','12ABC34501DE12');
 begin perform public.nucleo_review_verification(v,'verified','Fake source','Self approval');raise exception 'owner self-review';exception when insufficient_privilege then null;end;
 perform set_config('nucleo.test.release_a',listing::text,true);perform set_config('nucleo.test.verify_a',v::text,true);perform set_config('nucleo.test.org_a',org::text,true);
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000072',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$
declare org uuid; listing uuid; v uuid;
begin
 perform public.nucleo_complete_registration('Owner B','company','Agency B');
 select id into org from nucleo.organizations;
 listing:=public.nucleo_panel_create_draft(org,'apartment','sale','Test B',110000);
 perform public.nucleo_save_listing_intake(listing,0,'{"street":"Rua Teste","street_number":"123","complement":"Apto 1","neighborhood":"Centro","city":"Curitiba","uf":"PR"}');
 v:=public.nucleo_submit_verification(org,'67890-J','PR','12345678000190');
 perform set_config('nucleo.test.release_b',listing::text,true);perform set_config('nucleo.test.verify_b',v::text,true);
 begin perform public.nucleo_release_status(current_setting('nucleo.test.release_a')::uuid);raise exception 'cross tenant release read';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000073',true);
select set_config('request.jwt.claim.aal','aal2',true);
do $$
begin
 perform public.nucleo_review_verification(current_setting('nucleo.test.verify_a')::uuid,'verified','Fixture official source','Synthetic test only');
 perform public.nucleo_review_verification(current_setting('nucleo.test.verify_b')::uuid,'verified','Fixture official source','Synthetic test only');
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000071',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$
begin
 if public.nucleo_request_release(current_setting('nucleo.test.release_a')::uuid)<>'ready' then raise exception 'direct release failed';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000072',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$
begin
 if public.nucleo_request_release(current_setting('nucleo.test.release_b')::uuid)<>'ready' then raise exception 'duplicate signal incorrectly blocked release';end if;
 if public.nucleo_release_status(current_setting('nucleo.test.release_b')::uuid) ? 'flags' then raise exception 'cross tenant signal exposed';end if;
 begin perform public.nucleo_review_dashboard();raise exception 'unauthorized review dashboard';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000073',true);
select set_config('request.jwt.claim.aal','aal2',true);
do $$
begin
 if jsonb_array_length(public.nucleo_review_dashboard()->'flags')<>1 then raise exception 'duplicate candidate missing';end if;
 perform public.nucleo_review_verification(current_setting('nucleo.test.verify_a')::uuid,'revoked','Fixture official source','Synthetic revocation');
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000071',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$
begin
 if public.nucleo_release_status(current_setting('nucleo.test.release_a')::uuid)->>'state'<>'stale' then raise exception 'revoked credential still eligible';end if;
end $$;
reset role;
set local role anon;
do $$ begin
 if has_function_privilege(current_user,'public.nucleo_review_dashboard()','EXECUTE') or has_function_privilege(current_user,'public.nucleo_request_release(uuid)','EXECUTE') then raise exception 'anonymous release access';end if;
end $$;
reset role;
rollback;
select 'PASS: credential gating, staff boundary, direct release, duplicate exception, revocation and tenant isolation' as result;
