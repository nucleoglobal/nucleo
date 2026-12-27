begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000171','structure-owner@example.test',now()),
('00000000-0000-4000-8000-000000000172','structure-admin@example.test',now()),
('00000000-0000-4000-8000-000000000173','structure-manager-a@example.test',now()),
('00000000-0000-4000-8000-000000000174','structure-manager-b@example.test',now()),
('00000000-0000-4000-8000-000000000175','structure-agent-a@example.test',now()),
('00000000-0000-4000-8000-000000000176','structure-agent-b@example.test',now()),
('00000000-0000-4000-8000-000000000177','structure-other@example.test',now());
insert into nucleo.organizations(id,public_name,kind,state,created_by) values
('10000000-0000-4000-8000-000000000171','Structure agency','company','pending','00000000-0000-4000-8000-000000000171'),
('10000000-0000-4000-8000-000000000177','Structure other','company','pending','00000000-0000-4000-8000-000000000177');
insert into nucleo.organization_memberships(id,organization_id,user_id,role_key) values
('20000000-0000-4000-8000-000000000171','10000000-0000-4000-8000-000000000171','00000000-0000-4000-8000-000000000171','owner'),
('20000000-0000-4000-8000-000000000172','10000000-0000-4000-8000-000000000171','00000000-0000-4000-8000-000000000172','administrator'),
('20000000-0000-4000-8000-000000000173','10000000-0000-4000-8000-000000000171','00000000-0000-4000-8000-000000000173','manager'),
('20000000-0000-4000-8000-000000000174','10000000-0000-4000-8000-000000000171','00000000-0000-4000-8000-000000000174','manager'),
('20000000-0000-4000-8000-000000000175','10000000-0000-4000-8000-000000000171','00000000-0000-4000-8000-000000000175','agent'),
('20000000-0000-4000-8000-000000000176','10000000-0000-4000-8000-000000000171','00000000-0000-4000-8000-000000000176','agent'),
('20000000-0000-4000-8000-000000000177','10000000-0000-4000-8000-000000000177','00000000-0000-4000-8000-000000000177','owner');

insert into nucleo.profiles(user_id,display_name) values
('00000000-0000-4000-8000-000000000171','Director'),
('00000000-0000-4000-8000-000000000173','Manager A'),
('00000000-0000-4000-8000-000000000174','Manager B'),
('00000000-0000-4000-8000-000000000175','Agent A'),
('00000000-0000-4000-8000-000000000176','Agent B'),
('00000000-0000-4000-8000-000000000177','Outsider');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000171',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000171'; team_a uuid; team_b uuid;
begin
 team_a:=(public.nucleo_structure_snapshot(org)->'teams'->0->>'id')::uuid;
 perform public.nucleo_structure_team(org,team_a,'Equipe A','20000000-0000-4000-8000-000000000173');
 team_b:=public.nucleo_structure_team(org,null,'Equipe B','20000000-0000-4000-8000-000000000174');
 perform public.nucleo_structure_move(org,'20000000-0000-4000-8000-000000000175',team_a,null);
 perform public.nucleo_structure_move(org,'20000000-0000-4000-8000-000000000176',team_b,null);
 perform set_config('nucleo.test.profile_a',team_a::text,true);
 perform set_config('nucleo.test.profile_b',team_b::text,true);
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000175',true);
do $$
declare req uuid; org uuid:='10000000-0000-4000-8000-000000000171';
begin
 if public.nucleo_profile_name_status()->>'name' is distinct from 'Agent A' then raise exception 'initial profile changed';end if;
 if public.nucleo_profile_name_request('Agent A new') is distinct from 'pending' then raise exception 'managed change not pending';end if;
 req:=(public.nucleo_profile_name_status()->'request'->>'id')::uuid;
 perform set_config('nucleo.test.profile_request',req::text,true);
 update nucleo.profiles set display_name='Bypass' where user_id=auth.uid();
 if public.nucleo_profile_name_status()->>'name' is distinct from 'Agent A' then raise exception 'direct name bypass';end if;
 begin perform public.nucleo_profile_name_decide(org,req,true);raise exception 'self approval';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_profile_name_request('   ');raise exception 'invalid name accepted';exception when invalid_parameter_value then null;end;
 insert into storage.objects(bucket_id,name) values('nucleo-profile-photos',auth.uid()::text||'/avatar.webp');
 if not (public.nucleo_profile_name_status()->>'has_photo')::boolean then raise exception 'missing photo';end if;
 begin insert into storage.objects(bucket_id,name) values('nucleo-profile-photos','00000000-0000-4000-8000-000000000176/avatar.webp');raise exception 'foreign avatar insert';exception when insufficient_privilege then null;end;
 begin insert into storage.objects(bucket_id,name) values('nucleo-profile-photos',auth.uid()::text||'/other.webp');raise exception 'arbitrary path';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000174',true);
do $$
declare req uuid:=current_setting('nucleo.test.profile_request')::uuid; org uuid:='10000000-0000-4000-8000-000000000171';
begin
 if exists(select 1 from jsonb_array_elements(public.nucleo_notifications(org,'all',1)->'items') j(value) where j.value->>'target_id'=req::text) then raise exception 'cross team notification';end if;
 begin perform public.nucleo_profile_name_review(org,req);raise exception 'cross team detail';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_profile_name_decide(org,req,true);raise exception 'cross team approval';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000173',true);
do $$
declare req uuid:=current_setting('nucleo.test.profile_request')::uuid; org uuid:='10000000-0000-4000-8000-000000000171';
begin
 if not exists(select 1 from jsonb_array_elements(public.nucleo_notifications(org,'pending',1)->'items') j(value) where j.value->>'notification_key'='profile-name:'||req::text) then raise exception 'manager missing pending notification';end if;
 if public.nucleo_profile_name_review(org,req)->>'new_name' is distinct from 'Agent A new' then raise exception 'manager request detail missing';end if;
 if public.nucleo_profile_name_decide(org,req,true) is distinct from 'approved' then raise exception 'approval failed';end if;
 begin perform public.nucleo_profile_name_decide(org,req,true);raise exception 'duplicate approval';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000175',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000171'; req uuid:=current_setting('nucleo.test.profile_request')::uuid;
begin
 if public.nucleo_profile_name_status()->>'name' is distinct from 'Agent A new' then raise exception 'approved name missing';end if;
 if not exists(select 1 from jsonb_array_elements(public.nucleo_notifications(org,'all',1)->'items') j(value) where j.value->>'notification_key'='profile-result:'||req::text||':approved') then raise exception 'requester notification missing';end if;
 perform public.nucleo_profile_name_request('Rejected name');
 perform set_config('nucleo.test.reject_request',public.nucleo_profile_name_status()->'request'->>'id',true);
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000173',true);
do $$ begin
 if public.nucleo_profile_name_decide('10000000-0000-4000-8000-000000000171',current_setting('nucleo.test.reject_request')::uuid,false) is distinct from 'rejected' then raise exception 'rejection failed';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000175',true);
do $$ begin
 if public.nucleo_profile_name_status()->>'name' is distinct from 'Agent A new' then raise exception 'rejected name became active';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000171',true);
do $$ begin
 perform public.nucleo_structure_team('10000000-0000-4000-8000-000000000171',current_setting('nucleo.test.profile_a')::uuid,'Equipe A',null);
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000175',true);
do $$ begin
 if public.nucleo_profile_name_request('Free name') is distinct from 'approved' then raise exception 'unmanaged name not direct';end if;
 if public.nucleo_profile_name_status()->>'name' is distinct from 'Free name' then raise exception 'direct name not changed';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000176',true);
do $$ begin
 if exists(select 1 from storage.objects where bucket_id='nucleo-profile-photos' and name='00000000-0000-4000-8000-000000000175/avatar.webp') then raise exception 'foreign avatar read';end if;
end $$;
reset role;
set local role anon;
do $$ begin
 begin perform public.nucleo_profile_name_status();raise exception 'anonymous profile';exception when insufficient_privilege then null;end;
end $$;
reset role;
rollback;
select 'PASS: initial name, managed approval, direct edit without manager, rejection, notifications and private avatar isolation' as result;
