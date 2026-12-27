-- A confirmed publication belongs to the inventory, not a permission snapshot.
-- Pending approvals remain tied to authorization history. Never revive explicit
-- stale/rejected requests, moderated offers, invalid credentials or revisions.
begin;
create or replace function nucleo.release_is_current(r nucleo.release_requests)
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$
 select exists(select 1 from nucleo.listings l join nucleo.listing_details d on d.listing_id=l.id
 join nucleo.professional_verifications v on v.id=r.verification_id and v.organization_id=l.organization_id
 join nucleo.organizations o on o.id=l.organization_id
 join nucleo.organization_memberships m on m.id=r.requester_member_id and m.organization_id=l.organization_id
 where not exists(select 1 from nucleo.listing_moderation_blocks b where b.listing_id=l.id) and l.availability='available' and l.id=r.listing_id and l.organization_id=r.organization_id and l.version=r.listing_version and d.revision=r.intake_revision
 and v.state='verified' and o.state='active' and m.state='active'
 and (r.state='ready' or r.policy_event_count=(select count(*) from nucleo.permission_change_events e where e.organization_id=r.organization_id)));
$$;


create or replace function nucleo.refresh_public_price()
returns trigger language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
begin
 if new.version<>old.version and new.price_cents<>old.price_cents then
  update nucleo.release_requests r set listing_version=new.version
  where r.listing_id=new.id and r.state='ready' and r.listing_version=old.version
    and exists(select 1 from nucleo.listing_details d where d.listing_id=new.id and d.revision=r.intake_revision);
 end if;
 return new;
end $$;

create or replace function nucleo.refresh_public_intake()
returns trigger language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare rid uuid;
begin
 update nucleo.release_requests r set intake_revision=new.revision
 where r.listing_id=new.listing_id and r.state='ready' and r.intake_revision=old.revision
 and nucleo.address_key(new)=nucleo.address_key(old) and new.postal_code is not distinct from old.postal_code
 and r.listing_version=(select version from nucleo.listings where id=new.listing_id)
 returning r.id into rid;
 if rid is not null then
  perform pg_advisory_xact_lock(hashtextextended(nucleo.address_key(new),749));
  perform nucleo.sync_public_listing_group(rid);
  perform nucleo.flag_address_candidates(rid);
 end if;
 if auth.uid() is not null then insert into nucleo.portfolio_events(listing_id,actor_id,kind,reason) values(new.listing_id,auth.uid(),'content','Informações da ficha atualizadas');end if;
 return new;
end $$;

-- Recover missing public links only for already approved, currently eligible offers.
-- Existing group links, IDs, content and approval history are preserved.
do $$ declare r record; begin
 for r in select rr.id from nucleo.release_requests rr
 where rr.state='ready' and nucleo.release_is_current(rr)
 and not exists(select 1 from nucleo.public_listing_group_links g where g.listing_id=rr.listing_id and g.release_id=rr.id)
 loop
  perform nucleo.sync_public_listing_group(r.id);
 end loop;
end $$;
commit;
