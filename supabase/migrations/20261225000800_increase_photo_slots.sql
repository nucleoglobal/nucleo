-- Extend the private photo slots without moving or deleting existing files.
begin;
create or replace function nucleo.can_access_draft_photo(p_name text,p_write boolean)
returns boolean language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare listing uuid;
begin
 if p_name is null or p_name !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/(0[1-9]|1[0-9]|2[0-5])$' then return false;end if;
 listing:=split_part(p_name,'/',1)::uuid;
 if p_write then return nucleo.can_edit_draft_content(listing);end if;
 return nucleo.can_read_draft(listing);
end $$;
revoke all on function nucleo.can_access_draft_photo(text,boolean) from public,anon,authenticated;
grant execute on function nucleo.can_access_draft_photo(text,boolean) to authenticated;
commit;
