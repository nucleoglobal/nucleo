begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000381','valuation-owner@example.test',now()),
('00000000-0000-4000-8000-000000000382','valuation-client@example.test',now()),
('00000000-0000-4000-8000-000000000383','valuation-other@example.test',now()),
('00000000-0000-4000-8000-000000000384','valuation-founder@example.test',now()),
('00000000-0000-4000-8000-000000000385','valuation-reviewer@example.test',now());
insert into nucleo.platform_owners(user_id) values('00000000-0000-4000-8000-000000000384');
insert into nucleo.platform_reviewers(user_id) values('00000000-0000-4000-8000-000000000385');
set local role authenticated;
select set_config('request.jwt.claim.aal','aal1',true);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000381',true);
do $$ declare org uuid; verification uuid; listing uuid; i integer; ids uuid[]:='{}';begin
 perform public.nucleo_complete_registration('Valuation Owner','company','Valuation Agency');
 select id into org from nucleo.organizations;
 perform set_config('nucleo.test.valuation_org',org::text,true);
 for i in 1..5 loop
  listing:=public.nucleo_panel_create_draft(org,'apartment','sale','Comparable '||i,(50000000+i*10000000)::bigint);
  perform public.nucleo_save_listing_intake(listing,0,jsonb_build_object('street','Rua Avaliação','street_number',(100+i)::text,'complement','Apto 1','postal_code','80000000','neighborhood','Água Verde','city','Curitiba','uf','PR','bedrooms',2,'parking',1,'area_m2',100));
  insert into storage.objects(bucket_id,name) values('nucleo-draft-photos',listing::text||'/01');
  ids:=array_append(ids,listing);
 end loop;
 perform set_config('nucleo.test.valuation_ids',ids::text,true);
 verification:=public.nucleo_submit_verification(org,'12345-J','PR','12345678000190');
 perform set_config('nucleo.test.valuation_verification',verification::text,true);
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000385',true);
select set_config('request.jwt.claim.aal','aal2',true);
select public.nucleo_review_verification(current_setting('nucleo.test.valuation_verification')::uuid,'verified','Fixture source','Test only');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000381',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$ declare lid uuid; r jsonb;begin
 foreach lid in array current_setting('nucleo.test.valuation_ids')::uuid[] loop
  if public.nucleo_request_release(lid)<>'ready' then raise exception 'fixture release failed';end if;
 end loop;
 r:=public.nucleo_valuation_create(current_setting('nucleo.test.valuation_org')::uuid,'apartment','sale','Curitiba','PR','Água Verde',100,2,1,null,false,null);
 if r->'report'->>'status'<>'estimated' or (r->'report'->>'sample_count')::int<>5 or (r->'report'->>'mid_cents')::numeric<>80000000 then raise exception 'wrong estimate: %',r;end if;
 if r->'consent' is distinct from 'null'::jsonb then raise exception 'professional evaluation acquired as contact';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000382',true);
select public.nucleo_complete_registration('Valuation Client','consumer',null);
do $$ declare r jsonb;begin
 begin perform public.nucleo_valuation_create(null,'apartment','sale','Curitiba','PR','Água Verde',100,2,1,null,false,null);raise exception 'missing acceptance allowed';exception when invalid_parameter_value then null;end;
 begin perform public.nucleo_valuation_create(null,'apartment','sale','Curitiba','PR','Água Verde',100,2,1,null,true,null);raise exception 'missing phone allowed';exception when invalid_parameter_value then null;end;
 if jsonb_array_length(public.nucleo_valuation_history(null))<>0 then raise exception 'unaccepted report persisted';end if;
 r:=public.nucleo_valuation_create(null,'apartment','sale','Curitiba','PR','Água Verde',100,2,1,null,true,'41999999999');
 if r->'report' is distinct from 'null'::jsonb then raise exception 'public report exposed before delivery';end if;
 perform set_config('nucleo.test.valuation_id',r->>'id',true);
 r:=public.nucleo_valuation_create(null,'apartment','sale','Curitiba','PR','Sem amostra',100,2,1,null,true,'41999999999');
 if r->'report' is distinct from 'null'::jsonb then raise exception 'public sample disclosed';end if;
 begin perform public.nucleo_valuation_history(current_setting('nucleo.test.valuation_org')::uuid);raise exception 'tenant history exposed';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000383',true);
select public.nucleo_complete_registration('Other Client','consumer',null);
do $$ begin
 if jsonb_array_length(public.nucleo_valuation_history(null))<>0 then raise exception 'foreign history exposed';end if;
 begin perform public.nucleo_valuation_revoke(current_setting('nucleo.test.valuation_id')::uuid);raise exception 'foreign consent revoked';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_control_valuation_queue();raise exception 'queue leaked';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000384',true);
do $$ begin
 begin perform public.nucleo_control_valuation_queue();raise exception 'founder without MFA allowed';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.aal','aal2',true);
do $$ begin
 if (public.nucleo_control_valuation_queue()->>'authorized')::int<>2 then raise exception 'authorized contacts missing';end if;
 if not exists(select 1 from jsonb_array_elements(public.nucleo_control_valuation_queue_v2(1,'')->'items') q where q->>'id'=current_setting('nucleo.test.valuation_id') and (q->'report'->>'mid_cents')::numeric=80000000) then raise exception 'internal estimate missing';end if;
 if not exists(select 1 from jsonb_array_elements(public.nucleo_control_valuation_queue_v2(1,'')->'items') q where q->'report'->>'status'='insufficient' and q->'report'->'mid_cents'='null'::jsonb) then raise exception 'invented internal estimate';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000382',true);
select set_config('request.jwt.claim.aal','aal1',true);
select public.nucleo_valuation_revoke(current_setting('nucleo.test.valuation_id')::uuid);
do $$ begin
 if not exists(select 1 from jsonb_array_elements(public.nucleo_valuation_history(null)) q where q->>'id'=current_setting('nucleo.test.valuation_id') and q->'consent'->>'revoked_at' is not null and q->'report'='null'::jsonb) then raise exception 'revocation removed report';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000384',true);
select set_config('request.jwt.claim.aal','aal2',true);
do $$ begin
 if (public.nucleo_control_valuation_queue()->>'authorized')::int<>1 or exists(select 1 from jsonb_array_elements(public.nucleo_control_valuation_queue()->'items') q where q->>'id'=current_setting('nucleo.test.valuation_id')) then raise exception 'revoked contact exposed';end if;
end $$;
reset role;
set local role anon;
do $$ begin
 if has_function_privilege(current_user,'public.nucleo_valuation_create(uuid,text,text,text,text,text,numeric,integer,integer,integer,boolean,text)','EXECUTE') then raise exception 'anonymous evaluation permitted';end if;
end $$;
reset role;
rollback;
select 'PASS: valuation sample median, insufficient data, required contact, tenant isolation, founder MFA and revocation' result;
