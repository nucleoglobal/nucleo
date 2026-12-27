begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000401','valuation-photo-owner@example.test',now()),
('00000000-0000-4000-8000-000000000402','valuation-photo-other@example.test',now()),
('00000000-0000-4000-8000-000000000403','valuation-photo-founder@example.test',now());
insert into nucleo.platform_owners(user_id) values('00000000-0000-4000-8000-000000000403');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000401',true);
select set_config('request.jwt.claim.aal','aal1',true);
select public.nucleo_complete_registration('Valuation Photo Owner','consumer',null);
do $$ declare r jsonb; vid uuid; k text;begin
 begin perform public.nucleo_valuation_create_v2(null,'apartment','sale','Curitiba','PR','Água Verde',100,2,1,null,true,null,'{}');raise exception 'phone omitted';exception when invalid_parameter_value then null;end;
 begin perform public.nucleo_valuation_create_v2(null,'apartment','sale','Curitiba','PR','Água Verde',100,2,1,null,true,'----------','{}');raise exception 'fake phone accepted';exception when invalid_parameter_value then null;end;
 begin perform public.nucleo_valuation_create_v2(null,'apartment','sale','Curitiba','PR','Água Verde',100,2,1,null,true,'41999999999','{"actor_id":"invalid"}');raise exception 'unknown details accepted';exception when invalid_parameter_value then null;end;
 if jsonb_array_length(public.nucleo_valuation_history(null))<>0 then raise exception 'invalid request persisted';end if;
 r:=public.nucleo_valuation_create_v2(null,'apartment','sale','Curitiba','PR','Água Verde',100,2,1,null,true,'41999999999','{"street":"Rua Privada","condo_features":"Piscina e spa","bathrooms":"2"}');
 if r->'report' is distinct from 'null'::jsonb or public.nucleo_valuation_history(null)->0->'report' is distinct from 'null'::jsonb then raise exception 'public receipt disclosed report';end if;
 vid:=(r->>'id')::uuid;perform set_config('nucleo.test.valuation_photo_id',vid::text,true);
 if r->'criteria'->'details'->>'street'<>'Rua Privada' then raise exception 'missing details';end if;
 if not public.nucleo_valuation_photo_can_upload(vid,'01') or public.nucleo_valuation_photo_can_upload(vid,'26') then raise exception 'slot check failed';end if;
 insert into storage.objects(bucket_id,name) values('nucleo-valuation-photos',vid::text||'/01'),('nucleo-valuation-photos',vid::text||'/25');
 begin insert into storage.objects(bucket_id,name) values('nucleo-valuation-photos',vid::text||'/26');raise exception 'overslot accepted';exception when insufficient_privilege then null;end;
 if public.nucleo_valuation_history(null)->0->'photos' is distinct from '["01","25"]'::jsonb then raise exception 'photos not in history';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000402',true);
select public.nucleo_complete_registration('Other Client','consumer',null);
do $$ declare vid uuid:=current_setting('nucleo.test.valuation_photo_id')::uuid;begin
 if public.nucleo_valuation_photo_can_upload(vid,'02') then raise exception 'cross user upload allowed';end if;
 if exists(select 1 from storage.objects where bucket_id='nucleo-valuation-photos' and name like vid::text||'/%') then raise exception 'cross user photo exposed';end if;
 begin insert into storage.objects(bucket_id,name) values('nucleo-valuation-photos',vid::text||'/02');raise exception 'cross user insert';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_control_valuation_queue_v2(1,'');raise exception 'queue exposed';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000403',true);
do $$ begin
 if exists(select 1 from storage.objects where bucket_id='nucleo-valuation-photos') then raise exception 'founder without MFA saw photos';end if;
 begin perform public.nucleo_control_valuation_queue_v2(1,'');raise exception 'founder without MFA saw queue';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.aal','aal2',true);
do $$ declare q jsonb;begin
 q:=public.nucleo_control_valuation_queue_v2(1,'Valuation Photo Owner');
 if (q->>'matched')::int<>1 or q->'items'->0->'photos' is distinct from '["01","25"]'::jsonb or q->'items'->0->'criteria'->'details'->>'condo_features'<>'Piscina e spa' or q->'items'->0->>'phone'<>'41999999999' then raise exception 'incomplete control queue';end if;
 if (select count(*) from storage.objects where bucket_id='nucleo-valuation-photos')<>2 then raise exception 'founder missing authorized photos';end if;
 if public.nucleo_valuation_photo_can_upload(current_setting('nucleo.test.valuation_photo_id')::uuid,'02') then raise exception 'founder can alter uploaded photos';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000401',true);
select set_config('request.jwt.claim.aal','aal1',true);
select public.nucleo_valuation_revoke(current_setting('nucleo.test.valuation_photo_id')::uuid);
do $$ begin
 if public.nucleo_valuation_photo_can_upload(current_setting('nucleo.test.valuation_photo_id')::uuid,'02') then raise exception 'revoked upload allowed';end if;
 if jsonb_array_length(public.nucleo_valuation_history(null)->0->'photos')<>2 then raise exception 'owner photo history lost';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000403',true);
select set_config('request.jwt.claim.aal','aal2',true);
do $$ begin
 if (public.nucleo_control_valuation_queue_v2(1,'')->>'matched')::int<>0 or exists(select 1 from storage.objects where bucket_id='nucleo-valuation-photos') then raise exception 'revoked photos/contacts exposed';end if;
end $$;
reset role;
do $$ begin
 if (select public from storage.buckets where id='nucleo-valuation-photos') is distinct from false then raise exception 'private bucket exposed';end if;
 if exists(select 1 from nucleo.public_photo_assets a join storage.objects o on o.id=a.photo_id where o.bucket_id='nucleo-valuation-photos') then raise exception 'valuation photos published';end if;
end $$;
rollback;
select 'PASS: required phone, complete valuation intake, private photos, access isolation, founder MFA and revocation' result;
