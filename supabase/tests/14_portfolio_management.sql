begin;
insert into auth.users(id,email,email_confirmed_at) values
('00000000-0000-4000-8000-000000000141','portfolio-owner@example.test',now()),
('00000000-0000-4000-8000-000000000142','portfolio-agent@example.test',now()),
('00000000-0000-4000-8000-000000000143','portfolio-reviewer@example.test',now()),
('00000000-0000-4000-8000-000000000144','portfolio-other@example.test',now());
insert into nucleo.platform_reviewers(user_id) values('00000000-0000-4000-8000-000000000143');
insert into nucleo.organizations(id,public_name,kind,state,created_by) values
('10000000-0000-4000-8000-000000000141','Portfolio Agency','company','pending','00000000-0000-4000-8000-000000000141'),
('10000000-0000-4000-8000-000000000144','Other Agency','company','pending','00000000-0000-4000-8000-000000000144');
insert into nucleo.organization_memberships(id,organization_id,user_id,role_key) values
('20000000-0000-4000-8000-000000000141','10000000-0000-4000-8000-000000000141','00000000-0000-4000-8000-000000000141','owner'),
('20000000-0000-4000-8000-000000000142','10000000-0000-4000-8000-000000000141','00000000-0000-4000-8000-000000000142','agent'),
('20000000-0000-4000-8000-000000000144','10000000-0000-4000-8000-000000000144','00000000-0000-4000-8000-000000000144','owner');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000141',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$
declare org uuid:='10000000-0000-4000-8000-000000000141'; listing uuid; v uuid;
begin
 perform public.nucleo_panel_set_permission(org,'20000000-0000-4000-8000-000000000142','listing.pause','assigned');
 perform public.nucleo_panel_set_policy(org,'listing.pause','agent','required');
 v:=public.nucleo_submit_verification(org,'141-J','PR','12345678000190');
 listing:=public.nucleo_panel_create_draft(org,'apartment','sale','Ficha carteira',40000000);
 perform public.nucleo_save_listing_intake(listing,0,'{"street":"Rua Privada","street_number":"12","complement":"Apto 22","postal_code":"80000000","neighborhood":"Água Verde","city":"Curitiba","uf":"PR","description":"Descrição inicial"}');
 if public.nucleo_portfolio_change(listing,0,'owner','{"owner_name":"Titular confidencial","owner_phone":"41999999999","owner_email":"private@example.test"}','Cadastro do proprietário')<>'applied' then raise exception 'owner save failed';end if;
 if public.nucleo_portfolio_change(listing,1,'terms','{"exclusive":true,"authorization":"written","commission_bps":600,"acquisition_date":"2026-12-01","exclusivity_until":"2027-06-01"}','Angariação')<>'applied' then raise exception 'terms save failed';end if;
 if public.nucleo_portfolio_change(listing,2,'assignment','{"member_id":"20000000-0000-4000-8000-000000000142"}','Designação')<>'applied' then raise exception 'assignment failed';end if;
 if public.nucleo_portfolio_detail(listing)->'owner'->>'name'<>'Titular confidencial' then raise exception 'private owner missing';end if;
 if (public.nucleo_portfolio_search(org,'Agua Verde','sale','apartment','available','20000000-0000-4000-8000-000000000142',30000000,50000000)->>'total')::int<>1 then raise exception 'portfolio search failed';end if;
 if (public.nucleo_portfolio_search(org,'','rent')->>'total')::int<>0 then raise exception 'purpose mismatch';end if;
 insert into storage.objects(bucket_id,name) values('nucleo-draft-photos',listing::text||'/01'),('nucleo-draft-photos',listing::text||'/02');
 perform public.nucleo_set_photo_order(listing,array['01','02'],array['02','01']);
 perform set_config('nucleo.test.expected_cover',(select id::text from storage.objects where bucket_id='nucleo-draft-photos' and name=listing::text||'/02'),true);
 perform set_config('nucleo.test.expected_second',(select id::text from storage.objects where bucket_id='nucleo-draft-photos' and name=listing::text||'/01'),true);
 if public.nucleo_photo_order(listing) is distinct from array['02','01'] then raise exception 'photo order failed';end if;
 begin perform public.nucleo_set_photo_order(listing,array['02','01'],array['02','02']);raise exception 'duplicate slot accepted';exception when invalid_parameter_value then null;end;
 perform set_config('nucleo.test.portfolio_listing',listing::text,true);
 perform set_config('nucleo.test.portfolio_credential',v::text,true);
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000143',true);
select set_config('request.jwt.claim.aal','aal2',true);
select public.nucleo_review_verification(current_setting('nucleo.test.portfolio_credential')::uuid,'verified','Fixture source','Test only');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000141',true);
select set_config('request.jwt.claim.aal','aal1',true);
do $$
declare l uuid:=current_setting('nucleo.test.portfolio_listing')::uuid;
begin
 if public.nucleo_request_release(l)<>'ready' then raise exception 'publish failed';end if;
 perform public.nucleo_panel_change_price(l,1,42000000,'Novo valor');
 perform public.nucleo_save_listing_intake(l,1,'{"street":"Rua Privada","street_number":"12","complement":"Apto 22","postal_code":"80000000","neighborhood":"Água Verde","city":"Curitiba","uf":"PR","description":"Descrição atualizada"}');
 if public.nucleo_release_status(l)->>'state'<>'ready' then raise exception 'authorized content or price edit unpublishes offer';end if;
end $$;
reset role;
set local role anon;
do $$
declare item jsonb; detail jsonb;
begin
 item:=public.nucleo_public_catalog()->'items'->0;
 if (item->>'price_cents')::bigint<>42000000 then raise exception 'price not synchronized';end if;
 detail:=public.nucleo_public_property((item->>'id')::uuid,'sale');
 if detail::text not like '%Descrição atualizada%' or detail::text like '%Titular confidencial%' or detail::text like '%private@example.test%' or detail::text like '%commission_bps%' then raise exception 'public/private projection failed';end if;
 if item->>'cover_photo' is distinct from current_setting('nucleo.test.expected_cover') then raise exception 'catalog cover differs from selected slot';end if;
 if detail->>'cover_photo' is distinct from item->>'cover_photo' or detail->'offers'->0->'photos' is distinct from jsonb_build_array(current_setting('nucleo.test.expected_cover'),current_setting('nucleo.test.expected_second')) then raise exception 'cover order missing';end if;
 if has_function_privilege(current_user,'public.nucleo_portfolio_detail(uuid)','EXECUTE') then raise exception 'anonymous private access';end if;
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000142',true);
do $$
declare l uuid:=current_setting('nucleo.test.portfolio_listing')::uuid; req uuid;
begin
 if public.nucleo_portfolio_detail(l)->'owner' <> 'null'::jsonb then raise exception 'owner leaked to broker';end if;
 begin perform public.nucleo_portfolio_change(l,3,'terms','{"commission_bps":200}','Unauthorized');raise exception 'terms permission bypass';exception when insufficient_privilege then null;end;
 if public.nucleo_portfolio_change(l,3,'availability','{"availability":"reserved"}','Solicita reserva')<>'pending' then raise exception 'approval bypass';end if;
 if public.nucleo_release_status(l)->>'state'<>'ready' then raise exception 'pending request removed offer';end if;
 req:=(public.nucleo_portfolio_detail(l)->'pending'->>'id')::uuid;
 perform set_config('nucleo.test.portfolio_request',req::text,true);
 begin perform public.nucleo_portfolio_decide(req,true,'Self approves');raise exception 'self approval';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000141',true);
do $$
declare l uuid:=current_setting('nucleo.test.portfolio_listing')::uuid;
begin
 if public.nucleo_portfolio_decide(current_setting('nucleo.test.portfolio_request')::uuid,true,'Reserva aprovada')<>'approved' then raise exception 'approval failed';end if;
 if public.nucleo_portfolio_detail(l)->>'availability'<>'reserved' then raise exception 'reservation missing';end if;
 begin perform public.nucleo_request_release(l);raise exception 'reserved publication allowed';exception when insufficient_privilege then null;end;
end $$;
reset role;
set local role anon;
do $$ begin if (public.nucleo_public_catalog()->>'total')::int<>0 then raise exception 'reserved offer visible';end if;end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000144',true);
do $$
declare l uuid:=current_setting('nucleo.test.portfolio_listing')::uuid;
begin
 begin perform public.nucleo_portfolio_detail(l);raise exception 'tenant detail leak';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_portfolio_change(l,4,'availability','{"availability":"available"}','Unauthorized');raise exception 'cross tenant write';exception when insufficient_privilege then null;end;
 begin perform public.nucleo_set_photo_order(l,array['02','01'],array['01','02']);raise exception 'cross tenant photo order';exception when insufficient_privilege then null;end;
end $$;
reset role;
rollback;
select 'PASS: portfolio scopes, private owner, approvals, price/content sync, photo order, withdrawal and tenant isolation' as result;
