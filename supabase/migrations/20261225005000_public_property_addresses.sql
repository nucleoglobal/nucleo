begin;
-- Address projection is deliberately restricted to offers currently eligible for public display.
-- Street and house number are public; complement, exact unit and owner/management data are not.
create function public.nucleo_public_addresses(p_refs jsonb)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$begin
 if p_refs is null or jsonb_typeof(p_refs) is distinct from 'array' then raise exception 'invalid references' using errcode='22023'; end if;
 if jsonb_array_length(p_refs)>100 then raise exception 'invalid references' using errcode='22023'; end if;
 return (with refs as (
 select distinct group_id,purpose,advertiser_id from jsonb_to_recordset(p_refs) as r(group_id uuid,purpose text,advertiser_id uuid)
 where purpose in ('sale','rent') and group_id is not null
 ), chosen as (
 select distinct on (r.group_id,r.purpose,r.advertiser_id) r.group_id,r.purpose,r.advertiser_id as requested_advertiser,
 e.advertiser_id,d.street,d.street_number,d.postal_code,d.neighborhood,d.city,d.uf
 from refs r join nucleo.public_eligible_offers e on e.group_id=r.group_id and e.purpose=r.purpose and (r.advertiser_id is null or e.advertiser_id=r.advertiser_id)
 join nucleo.listing_details d on d.listing_id=e.listing_id
 order by r.group_id,r.purpose,r.advertiser_id,e.price_cents,e.advertiser_id,e.listing_id
 )
 select coalesce(jsonb_agg(to_jsonb(chosen)),'[]'::jsonb) from chosen);
end$$;
revoke all on function public.nucleo_public_addresses(jsonb) from public,anon,authenticated;
grant execute on function public.nucleo_public_addresses(jsonb) to anon,authenticated;
commit;
