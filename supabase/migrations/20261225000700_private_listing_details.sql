-- Listing-specific private intake; canonical matching and publication are separate.
begin;
create table nucleo.listing_details (
 listing_id uuid primary key references nucleo.listings(id),
 revision bigint not null default 1 check(revision>0),
 street text not null check(char_length(btrim(street)) between 2 and 200),
 street_number text not null check(char_length(btrim(street_number)) between 1 and 30),
 complement text not null default '' check(char_length(complement)<=100),
 neighborhood text not null check(char_length(btrim(neighborhood)) between 2 and 120),
 city text not null check(char_length(btrim(city)) between 2 and 120),
 uf text not null check(uf in ('AC','AL','AP','AM','BA','CE','DF','ES','GO','MA','MT','MS','MG','PA','PB','PR','PE','PI','RJ','RN','RS','RO','RR','SC','SP','SE','TO')),
 postal_code text check(postal_code is null or postal_code ~ '^[0-9]{8}$'),
 area_m2 numeric(12,2) check(area_m2>0 and area_m2<=1000000000),
 bedrooms integer check(bedrooms between 0 and 100),
 suites integer check(suites between 0 and 100 and (bedrooms is null or suites<=bedrooms)),
 bathrooms integer check(bathrooms between 0 and 100),
 parking integer check(parking between 0 and 100),
 condo_cents bigint check(condo_cents between 0 and 9007199254740991),
 iptu_annual_cents bigint check(iptu_annual_cents between 0 and 9007199254740991),
 description text not null default '' check(char_length(description)<=10000),
 features text not null default '' check(char_length(features)<=2000),
 updated_at timestamptz not null default now()
);
alter table nucleo.listing_details enable row level security;
revoke all on nucleo.listing_details from public,anon,authenticated;

create function nucleo.can_edit_draft_content(p_listing uuid)
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$
 select exists(select 1 from nucleo.listings l join nucleo.organization_memberships m on m.organization_id=l.organization_id
 cross join lateral nucleo.get_listing_action_policy(l.organization_id,'listing.edit_content') p
 where l.id=p_listing and m.user_id=auth.uid() and m.state='active' and nucleo.can_read_draft(l.id)
 and (p.effective_scope='organization' or (p.effective_scope='own' and m.id=l.created_by_membership_id) or (p.effective_scope='assigned' and m.id=l.assigned_membership_id)));
$$;
revoke all on function nucleo.can_edit_draft_content(uuid) from public,anon,authenticated;
grant execute on function nucleo.can_edit_draft_content(uuid) to authenticated;

create function public.nucleo_listing_intake(p_listing uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
begin
 if not nucleo.can_read_draft(p_listing) then raise exception 'draft unavailable' using errcode='42501';end if;
 return (select jsonb_build_object('id',l.id,'title',l.title,'organization_id',l.organization_id,'category',p.category,'purpose',l.purpose,'price_cents',l.price_cents,'can_edit',nucleo.can_edit_draft_content(l.id),'details',to_jsonb(d))
 from nucleo.listings l join nucleo.canonical_properties p on p.id=l.property_id left join nucleo.listing_details d on d.listing_id=l.id where l.id=p_listing);
end $$;
create function public.nucleo_save_listing_intake(p_listing uuid,p_revision bigint,p_details jsonb)
returns bigint language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare d nucleo.listing_details%rowtype; current_revision bigint;
begin
 if not nucleo.can_edit_draft_content(p_listing) then raise exception 'draft unavailable' using errcode='42501';end if;
 perform 1 from nucleo.listings where id=p_listing for update;
 if not nucleo.can_edit_draft_content(p_listing) then raise exception 'draft unavailable' using errcode='42501';end if;
 select revision into current_revision from nucleo.listing_details where listing_id=p_listing;
 if p_revision is distinct from coalesce(current_revision,0) then raise exception 'stale intake' using errcode='22023';end if;
 if p_details is null or jsonb_typeof(p_details)<>'object' or octet_length(p_details::text)>50000 then raise exception 'invalid intake' using errcode='22023';end if;
 d:=jsonb_populate_record(null::nucleo.listing_details,p_details);
 insert into nucleo.listing_details(listing_id,revision,street,street_number,complement,neighborhood,city,uf,postal_code,area_m2,bedrooms,suites,bathrooms,parking,condo_cents,iptu_annual_cents,description,features)
 values(p_listing,coalesce(current_revision,0)+1,btrim(d.street),btrim(d.street_number),coalesce(btrim(d.complement),''),btrim(d.neighborhood),btrim(d.city),upper(btrim(d.uf)),d.postal_code,d.area_m2,d.bedrooms,d.suites,d.bathrooms,d.parking,d.condo_cents,d.iptu_annual_cents,coalesce(d.description,''),coalesce(d.features,''))
 on conflict(listing_id) do update set revision=excluded.revision,street=excluded.street,street_number=excluded.street_number,complement=excluded.complement,neighborhood=excluded.neighborhood,city=excluded.city,uf=excluded.uf,postal_code=excluded.postal_code,area_m2=excluded.area_m2,bedrooms=excluded.bedrooms,suites=excluded.suites,bathrooms=excluded.bathrooms,parking=excluded.parking,condo_cents=excluded.condo_cents,iptu_annual_cents=excluded.iptu_annual_cents,description=excluded.description,features=excluded.features,updated_at=now();
 return coalesce(current_revision,0)+1;
end $$;
revoke all on function public.nucleo_listing_intake(uuid),public.nucleo_save_listing_intake(uuid,bigint,jsonb) from public,anon,authenticated;
grant execute on function public.nucleo_listing_intake(uuid),public.nucleo_save_listing_intake(uuid,bigint,jsonb) to authenticated;

-- All images remain in a private storage bucket. Twelve fixed slots per draft.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('nucleo-draft-photos','nucleo-draft-photos',false,5242880,array['image/jpeg','image/png','image/webp']);
create function nucleo.can_access_draft_photo(p_name text,p_write boolean)
returns boolean language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare listing uuid;
begin
 if p_name is null or p_name !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/(0[1-9]|1[0-2])$' then return false;end if;
 listing:=split_part(p_name,'/',1)::uuid;
 if p_write then return nucleo.can_edit_draft_content(listing);end if;
 return nucleo.can_read_draft(listing);
end $$;
revoke all on function nucleo.can_access_draft_photo(text,boolean) from public,anon,authenticated;
grant execute on function nucleo.can_access_draft_photo(text,boolean) to authenticated;
create policy nucleo_draft_photo_read on storage.objects for select to authenticated using(bucket_id='nucleo-draft-photos' and nucleo.can_access_draft_photo(name,false));
create policy nucleo_draft_photo_insert on storage.objects for insert to authenticated with check(bucket_id='nucleo-draft-photos' and nucleo.can_access_draft_photo(name,true));
create policy nucleo_draft_photo_delete on storage.objects for delete to authenticated using(bucket_id='nucleo-draft-photos' and nucleo.can_access_draft_photo(name,true));
commit;
