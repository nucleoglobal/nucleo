-- Fix ambiguous PL/pgSQL identifier without changing routing rules.
begin;
create or replace function nucleo.flow_validate_scoped(p_org uuid,p_team uuid,p_rules jsonb)
returns void language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare r jsonb; t jsonb; seen uuid[]; mid uuid; w int;
begin
 if p_rules is null or jsonb_typeof(p_rules)<>'array' or octet_length(p_rules::text)>100000 then raise exception 'invalid rules' using errcode='22023';end if;
 for r in select value from jsonb_array_elements(p_rules) loop
  if r->>'mode'='team' then
   if p_team is not null or jsonb_typeof(r->'targets') is distinct from 'array' or jsonb_array_length(r->'targets')=0 then raise exception 'invalid team rule' using errcode='22023';end if;
   perform nucleo.flow_validate(p_org,jsonb_build_array(r||'{"mode":"queue","targets":[]}'::jsonb));
   seen:='{}'::uuid[];
   for t in select value from jsonb_array_elements(r->'targets') loop
    if jsonb_typeof(t)<>'object' or not(t ?& array['id','weight']) or (t-array['id','weight'])<>'{}'::jsonb or coalesce(t->>'id','') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' or jsonb_typeof(t->'weight') is distinct from 'number' or coalesce(t->>'weight','') !~ '^[0-9]{1,3}$' then raise exception 'invalid team target' using errcode='22023';end if;
    mid:=(t->>'id')::uuid;w:=(t->>'weight')::int;
    if mid=any(seen) or w not between 1 and 100 or not exists(select 1 from nucleo.organization_teams where organization_id=p_org and id=mid) then raise exception 'team unavailable' using errcode='22023';end if;
    seen:=array_append(seen,mid);
   end loop;
  else
   perform nucleo.flow_validate(p_org,jsonb_build_array(r));
   if p_team is not null and exists(select 1 from jsonb_array_elements(r->'targets') as target(item) where not nucleo.flow_team_participant(p_org,p_team,(target.item->>'id')::uuid)) then raise exception 'participant outside team' using errcode='22023';end if;
  end if;
 end loop;
end $$;

commit;
