begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000281','hub-owner@example.test',now()),
('00000000-0000-4000-8000-000000000282','hub-admin@example.test',now()),
('00000000-0000-4000-8000-000000000283','hub-agent@example.test',now()),
('00000000-0000-4000-8000-000000000284','hub-foreign@example.test',now());
insert into nucleo.organizations(id,public_name,kind,state,created_by) values
('10000000-0000-4000-8000-000000000281','Hub agency','company','pending','00000000-0000-4000-8000-000000000281'),
('10000000-0000-4000-8000-000000000284','Outside hub','company','pending','00000000-0000-4000-8000-000000000284');
insert into nucleo.organization_memberships(id,organization_id,user_id,role_key) values
('20000000-0000-4000-8000-000000000281','10000000-0000-4000-8000-000000000281','00000000-0000-4000-8000-000000000281','owner'),
('20000000-0000-4000-8000-000000000282','10000000-0000-4000-8000-000000000281','00000000-0000-4000-8000-000000000282','administrator'),
('20000000-0000-4000-8000-000000000283','10000000-0000-4000-8000-000000000281','00000000-0000-4000-8000-000000000283','agent'),
('20000000-0000-4000-8000-000000000284','10000000-0000-4000-8000-000000000284','00000000-0000-4000-8000-000000000284','owner');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000281',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000281'; cid uuid; a uuid; b uuid; batch uuid; result jsonb; row_data jsonb; rows jsonb;
begin
 cid:=public.nucleo_integration_channel_save(org,'zap','Normal',null,'Destaque',1,'Super destaque',2,false);
 perform set_config('nucleo.test.hub_channel',cid::text,true);
 a:=public.nucleo_panel_create_draft(org,'house','sale','Casa A',40000000);
 b:=public.nucleo_panel_create_draft(org,'house','sale','Casa B',40000000);
 perform set_config('nucleo.test.hub_listing',a::text,true);
 perform set_config('nucleo.test.hub_listing_b',b::text,true);
 perform public.nucleo_integration_listing_save(a,jsonb_build_array(jsonb_build_object('channel_id',cid,'kind','highlight')));
 if public.nucleo_integration_listing_channels(a)->'channels'->0->>'selected' is distinct from 'highlight' then raise exception 'selection not saved';end if;
 begin perform public.nucleo_integration_listing_save(b,jsonb_build_array(jsonb_build_object('channel_id',cid,'kind','highlight')));raise exception 'overbooked tier';exception when invalid_parameter_value then null;end;
 perform public.nucleo_integration_listing_save(b,jsonb_build_array(jsonb_build_object('channel_id',cid,'kind','premium')));
 begin perform public.nucleo_integration_channel_save(org,'zap','Normal',null,'Destaque',null,'Super destaque',2,false);raise exception 'contract removed with allocated plan';exception when invalid_parameter_value then null;end;
 if public.nucleo_release_status(a)->>'state' is distinct from 'none' then raise exception 'planning unexpectedly published';end if;
 perform public.nucleo_integration_listing_save(a,'[]');
 begin perform public.nucleo_integration_publish(a,jsonb_build_array(jsonb_build_object('channel_id',cid,'kind','standard')));raise exception 'unverified publish allowed';exception when insufficient_privilege then null;end;
 if public.nucleo_integration_listing_channels(a)->'channels'->0->>'selected' is not null then raise exception 'failed publish did not roll back selection';end if;
 perform public.nucleo_integration_listing_save(b,jsonb_build_array(jsonb_build_object('channel_id',cid,'kind','highlight')));
 row_data:='{"external_ref":"OLD-001","category":"apartment","purpose":"sale","title":"Imported apartment","price_cents":45000000,"details":{"street":"Rua Teste","street_number":"10","neighborhood":"Centro","city":"Curitiba","uf":"PR","description":"Imported description"}}';
 rows:=jsonb_build_array(row_data,row_data,jsonb_build_object('external_ref','BAD','error','Dados inválidos.'));
 batch:=public.nucleo_integration_import_preview(org,'Kenlo',rows);
 result:=public.nucleo_integration_import_detail(org,batch,1);
 if result->'counts'->>'ready' is distinct from '1' or result->'counts'->>'duplicate' is distinct from '1' or result->'counts'->>'invalid' is distinct from '1' then raise exception 'preview classification failed: %',result;end if;
 perform set_config('nucleo.test.hub_batch',batch::text,true);
 result:=public.nucleo_integration_import_commit(org,batch);
 if result->'counts'->>'imported' is distinct from '1' then raise exception 'import failed: %',result;end if;
 if public.nucleo_release_status((result->'rows'->0->>'listing_id')::uuid)->>'state' is distinct from 'none' then raise exception 'import published draft';end if;
 result:=public.nucleo_integration_import_commit(org,batch);
 if result->'counts'->>'imported' is distinct from '1' then raise exception 'repeat commit';end if;
 batch:=public.nucleo_integration_import_preview(org,'kenlo',jsonb_build_array(row_data));
 if public.nucleo_integration_import_detail(org,batch,1)->'counts'->>'duplicate' is distinct from '1' then raise exception 'prior reference not deduplicated';end if;
 perform public.nucleo_integration_import_cancel(org,batch);
 if public.nucleo_integration_import_detail(org,batch,1)->>'state' is distinct from 'cancelled' then raise exception 'cancel failed';end if;
 perform public.nucleo_integration_access_set(org,'20000000-0000-4000-8000-000000000282',true);
end $$;
reset role;
update nucleo.listings set availability='sold' where id=current_setting('nucleo.test.hub_listing_b')::uuid;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000281',true);
do $$ begin
 if public.nucleo_integration_listing_channels(current_setting('nucleo.test.hub_listing_b')::uuid)->'channels'->0->>'selected' is not null then raise exception 'sold listing still reserves highlight';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000282',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000281';
begin
 if not public.nucleo_integration_can_manage(org) then raise exception 'delegated admin denied';end if;
 if jsonb_array_length(public.nucleo_integration_snapshot(org)->'channels')<>1 then raise exception 'delegated hub missing';end if;
 begin perform public.nucleo_integration_access_set(org,'20000000-0000-4000-8000-000000000282',true);raise exception 'admin self grants';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000283',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000281';
begin
 begin perform public.nucleo_integration_snapshot(org);raise exception 'agent management access';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_integration_import_commit(org,current_setting('nucleo.test.hub_batch')::uuid);raise exception 'agent import access';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_integration_listing_save(current_setting('nucleo.test.hub_listing')::uuid,'[]');raise exception 'agent edited other listing';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000284',true);
do $$
begin
 begin perform public.nucleo_integration_snapshot('10000000-0000-4000-8000-000000000281');raise exception 'cross org hub';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_integration_import_detail('10000000-0000-4000-8000-000000000281',current_setting('nucleo.test.hub_batch')::uuid,1);raise exception 'cross org import';exception when insufficient_privilege then null;end;
end $$;
reset role;
set local role anon;
do $$ begin
 begin perform public.nucleo_integration_can_manage('10000000-0000-4000-8000-000000000281');raise exception 'anonymous access';exception when insufficient_privilege then null;end;
end $$;
reset role;
rollback;
select 'PASS: integration isolation, delegated access, per-tier quota, nonpublishing plans, staged imports, deduplication and idempotent commit' as result;
