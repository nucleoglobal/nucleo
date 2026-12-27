begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000151','reference-owner@example.test',now()),
('00000000-0000-4000-8000-000000000152','reference-other@example.test',now());
insert into nucleo.organizations(id,public_name,kind,state,created_by) values
('10000000-0000-4000-8000-000000000151','Squadra Imobiliária','company','pending','00000000-0000-4000-8000-000000000151'),
('10000000-0000-4000-8000-000000000152','Squadra Outra','company','pending','00000000-0000-4000-8000-000000000152');
insert into nucleo.organization_memberships(id,organization_id,user_id,role_key) values
('20000000-0000-4000-8000-000000000151','10000000-0000-4000-8000-000000000151','00000000-0000-4000-8000-000000000151','owner'),
('20000000-0000-4000-8000-000000000152','10000000-0000-4000-8000-000000000152','00000000-0000-4000-8000-000000000152','owner');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000151',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000151'; a uuid; b uuid; found_item jsonb;
begin
 a:=public.nucleo_panel_create_draft(org,'apartment','sale','Mesmo título',50000000);
 b:=public.nucleo_panel_create_draft(org,'apartment','sale','Mesmo título',60000000);
 if public.nucleo_listing_intake(a)->>'reference_code' is distinct from 'SQU-01' or public.nucleo_listing_intake(b)->>'reference_code' is distinct from 'SQU-02' then raise exception 'sequential references failed';end if;
 if (public.nucleo_portfolio_search(org,'squ01')->>'total')::int<>1 then raise exception 'normalized code lookup failed';end if;
 found_item:=public.nucleo_portfolio_search(org,'squ-01')->'items'->0;
 if found_item->>'id' is distinct from a::text or found_item->>'cover_slot' is not null then raise exception 'code lookup or empty cover failed';end if;
 insert into storage.objects(bucket_id,name) values('nucleo-draft-photos',a::text||'/01'),('nucleo-draft-photos',a::text||'/02');
 perform public.nucleo_set_photo_order(a,array['01','02'],array['02','01']);
 if public.nucleo_portfolio_search(org,'SQU-01')->'items'->0->>'cover_slot' is distinct from '02' then raise exception 'cover preference failed';end if;
 delete from storage.objects where bucket_id='nucleo-draft-photos' and name=a::text||'/02';
 if public.nucleo_portfolio_search(org,'SQU-01')->'items'->0->>'cover_slot' is distinct from '01' then raise exception 'cover fallback failed';end if;
 perform public.nucleo_panel_change_price(a,1,52000000,'Alteração de valor');
 if public.nucleo_listing_intake(a)->>'reference_code' is distinct from 'SQU-01' then raise exception 'reference changed after price edit';end if;
 for i in 3..101 loop
  b:=public.nucleo_panel_create_draft(org,'apartment','sale','Ficha carteira',50000000);
 end loop;
 if public.nucleo_listing_intake(b)->>'reference_code' is distinct from 'SQU-101' then raise exception 'reference truncated';end if;
 perform set_config('nucleo.test.reference_listing',a::text,true);
end $$;
reset role;
do $$ begin
 if (select prefix from nucleo.organization_listing_sequences where organization_id='10000000-0000-4000-8000-000000000152') is distinct from 'SQUA' then raise exception 'prefix collision unresolved';end if;
 begin
 update nucleo.listings set reference_code='AAA-01' where id=current_setting('nucleo.test.reference_listing')::uuid;
 raise exception 'reference could be changed';
 exception when invalid_parameter_value then null;end;
end $$;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000152',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000152'; a uuid;
begin
 a:=public.nucleo_panel_create_draft(org,'apartment','sale','Outro imóvel',50000000);
 if public.nucleo_listing_intake(a)->>'reference_code' is distinct from 'SQUA-01' then raise exception 'independent sequence failed';end if;
 if (public.nucleo_portfolio_search(org,'SQU-01')->>'total')::int<>0 then raise exception 'reference leaked between tenants';end if;
 begin perform public.nucleo_portfolio_search('10000000-0000-4000-8000-000000000151','SQU-01');raise exception 'cross tenant search';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_listing_intake(current_setting('nucleo.test.reference_listing')::uuid);raise exception 'cross tenant intake';exception when insufficient_privilege then null;end;
end $$;
reset role;
set local role anon;
do $$ begin
 if has_function_privilege(current_user,'public.nucleo_portfolio_search(uuid,text,text,text,text,uuid,bigint,bigint,integer)','EXECUTE') then raise exception 'anonymous portfolio access';end if;
end $$;
reset role;
rollback;
select 'PASS: stable organization references, collisions, cover selection, code search and tenant isolation' as result;
