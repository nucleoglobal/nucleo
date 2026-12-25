begin;
insert into auth.users(id,email,email_confirmed_at) values
 ('00000000-0000-4000-8000-000000000051','owner@example.test',now()),
 ('00000000-0000-4000-8000-000000000052','recipient@example.test',now()),
 ('00000000-0000-4000-8000-000000000053','other@example.test',now());
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000051',true);
do $$
declare org uuid; inv uuid; cancelled uuid;
begin
 perform public.nucleo_complete_registration('Owner','company','Company Test');
 select id into org from nucleo.organizations;
 inv:=public.nucleo_invite_member(org,'RECIPIENT@example.test','agent');
 cancelled:=public.nucleo_invite_member(org,'other@example.test','administrator');
 perform public.nucleo_revoke_invitation(org,cancelled);
 perform set_config('nucleo.test.inv_id',inv::text,true);
 perform set_config('nucleo.test.inv_org',org::text,true);
 perform set_config('nucleo.test.cancelled',cancelled::text,true);
 if jsonb_array_length(public.nucleo_org_invitations(org))<>2 then raise exception 'invitations missing';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000053',true);
do $$
begin
 perform public.nucleo_complete_registration('Other','consumer',null);
 if jsonb_array_length(public.nucleo_my_invitations())<>0 then raise exception 'wrong/cancelled invite leaked';end if;
 begin
  perform public.nucleo_accept_invitation(current_setting('nucleo.test.inv_id')::uuid);raise exception 'wrong recipient accepted';
 exception when insufficient_privilege then null;end;
 begin
  perform public.nucleo_accept_invitation(current_setting('nucleo.test.cancelled')::uuid);raise exception 'cancelled invitation accepted';
 exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000052',true);
do $$
begin
 perform public.nucleo_complete_registration('Recipient','consumer',null);
 if jsonb_array_length(public.nucleo_my_invitations())<>1 then raise exception 'invitation missing';end if;
 if public.nucleo_accept_invitation(current_setting('nucleo.test.inv_id')::uuid)<>current_setting('nucleo.test.inv_org')::uuid then raise exception 'wrong organization';end if;
 if (select role_key from nucleo.organization_memberships where user_id=auth.uid())<>'agent' then raise exception 'incorrect invited role';end if;
 if jsonb_array_length(public.nucleo_my_invitations())<>0 then raise exception 'accepted invite still available';end if;
 begin
  perform public.nucleo_accept_invitation(current_setting('nucleo.test.inv_id')::uuid);raise exception 'replay accepted';
 exception when insufficient_privilege then null;end;
 begin
  perform public.nucleo_invite_member(current_setting('nucleo.test.inv_org')::uuid,'other@example.test','administrator');raise exception 'agent invited administrator';
 exception when insufficient_privilege then null;end;
end $$;
reset role;
set local role anon;
do $$ begin
 if has_function_privilege(current_user,'public.nucleo_accept_invitation(uuid)','EXECUTE') then raise exception 'anonymous accept';end if;
end $$;
reset role;
rollback;
select 'PASS: verified recipient, invitation cancellation, roles, replay and anonymous denial' as result;
