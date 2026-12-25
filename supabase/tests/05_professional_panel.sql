begin;
insert into auth.users(id,email) values
('00000000-0000-4000-8000-000000000041','owner-a@example.test'),
('00000000-0000-4000-8000-000000000042','owner-b@example.test'),
('00000000-0000-4000-8000-000000000043','agent-a@example.test');
insert into nucleo.organizations(id,public_name,kind,state,created_by) values
('10000000-0000-4000-8000-000000000041','Agência A','company','pending','00000000-0000-4000-8000-000000000041'),
('10000000-0000-4000-8000-000000000042','Agência B','company','active','00000000-0000-4000-8000-000000000042');
insert into nucleo.organization_memberships(id,organization_id,user_id,role_key) values
('20000000-0000-4000-8000-000000000041','10000000-0000-4000-8000-000000000041','00000000-0000-4000-8000-000000000041','owner'),
('20000000-0000-4000-8000-000000000042','10000000-0000-4000-8000-000000000042','00000000-0000-4000-8000-000000000042','owner'),
('20000000-0000-4000-8000-000000000043','10000000-0000-4000-8000-000000000041','00000000-0000-4000-8000-000000000043','agent');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000041',true);
do $$
declare a uuid:='10000000-0000-4000-8000-000000000041'; b uuid:='10000000-0000-4000-8000-000000000042'; snapshot jsonb;
begin
 if jsonb_array_length(public.nucleo_my_organizations())<>1 then raise exception 'membership list leaks';end if;
 perform public.nucleo_panel_create_draft(a,'house','sale','Private owner draft',100000);
 perform public.nucleo_panel_set_permission(a,'20000000-0000-4000-8000-000000000043','listing.edit_price','own');
 perform public.nucleo_panel_set_policy(a,'listing.edit_price','agent','required');
 snapshot:=public.nucleo_panel_snapshot(a);
 if (snapshot->>'draftCount')::int<>1 or (snapshot->>'teamCount')::int<>2 or not (snapshot->>'canManage')::boolean then raise exception 'owner snapshot incorrect'; end if;
 begin
  perform public.nucleo_panel_snapshot(b);
  raise exception 'cross-tenant snapshot allowed';
 exception when insufficient_privilege then null; end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000043',true);
do $$
declare a uuid:='10000000-0000-4000-8000-000000000041'; draft uuid; result record; snapshot jsonb;
begin
 snapshot:=public.nucleo_panel_snapshot(a);
 if (snapshot->>'draftCount')::int<>0 or jsonb_array_length(snapshot->'team')<>0 or (snapshot->>'canManage')::boolean then raise exception 'agent scope expanded';end if;
 draft:=public.nucleo_panel_create_draft(a,'apartment','rent','Private agent draft',200000);
 select * into result from public.nucleo_panel_change_price(draft,1,190000,'Proposed price');
 if result.outcome<>'pending' then raise exception 'approval bypassed';end if;
 perform set_config('nucleo.test.panel_request',result.request_id::text,true);
 snapshot:=public.nucleo_panel_snapshot(a);
 if (snapshot->>'draftCount')::int<>1 or (snapshot->>'pendingCount')::int<>1 then raise exception 'agent inventory incorrect';end if;
 begin
   perform public.nucleo_panel_set_policy(a,'listing.edit_price','agent','direct');
   raise exception 'agent elevated own access';
 exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000042',true);
do $$
begin
 if (public.nucleo_panel_snapshot('10000000-0000-4000-8000-000000000042')->>'draftCount')::int<>0 then raise exception 'competitor inventory leaked';end if;
 begin
   perform public.nucleo_panel_decide_price(current_setting('nucleo.test.panel_request')::uuid,true,'Cross tenant');
   raise exception 'cross tenant decision';
 exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000041',true);
do $$
begin
 if public.nucleo_panel_decide_price(current_setting('nucleo.test.panel_request')::uuid,true,'Approved')<>'approved' then raise exception 'owner decision failed';end if;
end $$;
reset role;
update nucleo.organization_memberships set state='revoked',revoked_at=now() where id='20000000-0000-4000-8000-000000000043';
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000043',true);
do $$
begin
 if jsonb_array_length(public.nucleo_my_organizations())<>0 then raise exception 'revoked workspace leaked';end if;
 begin
  perform public.nucleo_panel_snapshot('10000000-0000-4000-8000-000000000041');
  raise exception 'revoked user read panel';
 exception when insufficient_privilege then null;end;
end $$;
reset role;
set local role anon;
do $$
begin
 if has_function_privilege(current_user,'public.nucleo_panel_snapshot(uuid)','EXECUTE') or has_function_privilege(current_user,'public.nucleo_panel_create_draft(uuid,text,text,text,bigint)','EXECUTE') then raise exception 'anonymous panel access';end if;
end $$;
reset role;
rollback;
select 'PASS: panel tenant isolation, visible draft scope, approvals, revocation and anonymous denial' as result;
