begin;
insert into auth.users(id,email) values
 ('00000000-0000-4000-8000-000000000021','owner-a@example.invalid'),
 ('00000000-0000-4000-8000-000000000022','owner-b@example.invalid'),
 ('00000000-0000-4000-8000-000000000023','agent-a@example.invalid');
insert into nucleo.organizations(id,public_name,kind,state,created_by) values
 ('10000000-0000-4000-8000-000000000021','Agencia A','company','active','00000000-0000-4000-8000-000000000021'),
 ('10000000-0000-4000-8000-000000000022','Agencia B','company','active','00000000-0000-4000-8000-000000000022');
insert into nucleo.organization_memberships(id,organization_id,user_id,role_key) values
 ('20000000-0000-4000-8000-000000000021','10000000-0000-4000-8000-000000000021','00000000-0000-4000-8000-000000000021','owner'),
 ('20000000-0000-4000-8000-000000000022','10000000-0000-4000-8000-000000000022','00000000-0000-4000-8000-000000000022','owner'),
 ('20000000-0000-4000-8000-000000000023','10000000-0000-4000-8000-000000000021','00000000-0000-4000-8000-000000000023','agent');

set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000021',true);
select nucleo.set_member_permission('10000000-0000-4000-8000-000000000021','20000000-0000-4000-8000-000000000023','listing.edit_price','own');
select nucleo.set_approval_policy('10000000-0000-4000-8000-000000000021','listing.edit_price','agent',null,'required');

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000023',true);
do $$
declare new_id uuid; result_row record;
begin
 new_id:=nucleo.create_listing_draft('10000000-0000-4000-8000-000000000021','apartment','sale','Apartamento teste',65000000);
 perform set_config('nucleo.test.listing_id',new_id::text,true);
 if not exists(select 1 from nucleo.listings where id=new_id and state='draft') then raise exception 'draft not found'; end if;
 select * into result_row from nucleo.change_draft_price(new_id,1,62000000,'Proposta de ajuste');
 perform set_config('nucleo.test.request_id',result_row.request_id::text,true);
 if result_row.outcome<>'pending' then raise exception 'approval required not honored'; end if;
 if not exists(select 1 from nucleo.listings where id=new_id and price_cents=65000000 and version=1) then raise exception 'pending price applied'; end if;
 begin
   update nucleo.listings set price_cents=1 where id=new_id;
   raise exception 'direct price mutation bypass';
 exception when insufficient_privilege then null;
 end;
 begin
   perform nucleo.create_listing_draft('10000000-0000-4000-8000-000000000022','house','sale','Invalid other org',1);
   raise exception 'cross-tenant creation allowed';
 exception when insufficient_privilege then null;
 end;
 begin
   perform nucleo.decide_price_request(result_row.request_id,true,'Self approval attempt');
   raise exception 'agent approved own request';
 exception when insufficient_privilege then null;
 end;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000022',true);
do $$
begin
 if (select count(*) from nucleo.listings)<>0 or (select count(*) from nucleo.canonical_properties)<>0 or (select count(*) from nucleo.listing_price_requests)<>0 then raise exception 'private listing leaked to competitor'; end if;
 begin
   perform nucleo.decide_price_request(current_setting('nucleo.test.request_id')::uuid,true,'Cross tenant approval');
   raise exception 'cross-tenant approval allowed';
 exception when insufficient_privilege then null;
 end;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000021',true);
do $$
begin
 if nucleo.decide_price_request(current_setting('nucleo.test.request_id')::uuid,true,'Owner approved')<>'approved' then raise exception 'owner approval failed'; end if;
 if not exists(select 1 from nucleo.listings where id=current_setting('nucleo.test.listing_id')::uuid and price_cents=62000000 and version=2) then raise exception 'approved price not applied'; end if;
 if (select count(*) from nucleo.listing_price_history)<>1 then raise exception 'price history missing'; end if;
 perform nucleo.set_approval_policy('10000000-0000-4000-8000-000000000021','listing.edit_price','agent',null,'direct');
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000023',true);
do $$
declare result_row record;
begin
 select * into result_row from nucleo.change_draft_price(current_setting('nucleo.test.listing_id')::uuid,2,61000000,'Ajuste direto autorizado');
 if result_row.outcome<>'applied' or result_row.request_id is not null then raise exception 'direct price change did not apply'; end if;
 if not exists(select 1 from nucleo.listings where id=current_setting('nucleo.test.listing_id')::uuid and price_cents=61000000 and version=3 and state='draft') then raise exception 'direct price incorrect'; end if;
end $$;
reset role;
rollback;
select 'PASS: private draft, property/offer separation, price approval, audit history and tenant isolation' as result;
