begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000441','delivery-client@example.test',now()),
('00000000-0000-4000-8000-000000000442','delivery-founder@example.test',now()),
('00000000-0000-4000-8000-000000000443','delivery-outsider@example.test',now());
insert into nucleo.platform_owners(user_id) values('00000000-0000-4000-8000-000000000442');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000441',true);
select set_config('request.jwt.claim.aal','aal1',true);
select public.nucleo_complete_registration('Delivery Client','consumer',null);
do $$ declare r jsonb;vid uuid;begin
 r:=public.nucleo_valuation_create_v2(null,'apartment','sale','Curitiba','PR','Undefined sample region',100,2,1,null,true,'41999999999','{}');
 vid:=(r->>'id')::uuid;
 perform set_config('nucleo.test.delivery_id',vid::text,true);
 if (public.nucleo_valuation_history(null)->0->'report') is distinct from 'null'::jsonb then raise exception 'premature report';end if;
 begin perform public.nucleo_control_valuation_deliver(vid,40000000,45000000,50000000,'Reviewed estimate based on market evidence');raise exception 'customer released valuation';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000442',true);
do $$ begin
 begin perform public.nucleo_control_valuation_deliver(current_setting('nucleo.test.delivery_id')::uuid,40000000,45000000,50000000,'Reviewed estimate based on market evidence');raise exception 'founder without MFA released valuation';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.aal','aal2',true);
do $$ declare vid uuid:=current_setting('nucleo.test.delivery_id')::uuid;begin
 begin perform public.nucleo_control_valuation_deliver(vid,null,null,null,'Review of insufficient automatic estimate');raise exception 'empty estimate delivered';exception when invalid_parameter_value then null;end;
 begin perform public.nucleo_control_valuation_deliver(vid,50000000,45000000,40000000,'Invalid reversed range');raise exception 'invalid range delivered';exception when invalid_parameter_value then null;end;
 if public.nucleo_control_valuation_deliver(vid,40000000,45000000,50000000,'Reviewed estimate based on market evidence') is distinct from true then raise exception 'delivery failed';end if;
 if public.nucleo_control_valuation_deliver(vid,41000000,46000000,51000000,'Second attempted estimate overwrite') is distinct from false then raise exception 'delivered report overwritten';end if;
 if (public.nucleo_control_valuation_queue_v3(1,'Delivery Client',false)->'items'->0->>'delivered_at') is null then raise exception 'queue missing delivery';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000443',true);
select set_config('request.jwt.claim.aal','aal1',true);
select public.nucleo_complete_registration('Outside Client','consumer',null);
do $$ begin
 if jsonb_array_length(public.nucleo_valuation_history(null))<>0 then raise exception 'other customer received private valuation';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000441',true);
do $$ declare r jsonb;begin
 r:=public.nucleo_valuation_history(null)->0;
 if r->>'delivered_at' is null or (r->'report'->>'mid_cents')::bigint is distinct from 45000000 or r->'report'->>'method' is distinct from 'manual-reviewed-v1' then raise exception 'customer delivery missing';end if;
end $$;
reset role;
do $$ begin
 if (select count(*) from nucleo.valuation_deliveries where valuation_id=current_setting('nucleo.test.delivery_id')::uuid)<>1 then raise exception 'delivery audit missing';end if;
 if has_table_privilege('authenticated','nucleo.valuation_deliveries','INSERT') then raise exception 'direct delivery write';end if;
end $$;
rollback;
select 'PASS: delivery requires MFA, valid reviewed range, active request, immutable report and customer isolation' result;
