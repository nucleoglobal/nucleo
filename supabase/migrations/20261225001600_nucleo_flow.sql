-- Flow: versioned routing rules and transactional lead assignment.
begin;
create table nucleo.flow_versions(
 organization_id uuid not null references nucleo.organizations(id),
 revision bigint not null check(revision>0),
 rules jsonb not null check(jsonb_typeof(rules)='array'),
 activated_by uuid not null references auth.users(id),
 activated_at timestamptz not null default now(),
 primary key(organization_id,revision)
);
create table nucleo.flow_workspaces(
 organization_id uuid primary key references nucleo.organizations(id),
 revision bigint not null default 0 check(revision>=0)
);
-- Per-workspace request throttle. No business lead limits; only provider abuse protection.
create table nucleo.flow_ai_throttle(
 organization_id uuid primary key references nucleo.organizations(id),
 window_start timestamptz not null,
 requests integer not null check(requests>0)
);
alter table nucleo.flow_ai_throttle enable row level security;
revoke all on nucleo.flow_ai_throttle from public,anon,authenticated;
create table nucleo.flow_leads(
 id uuid primary key,
 organization_id uuid not null references nucleo.organizations(id),
 name text not null check(char_length(btrim(name)) between 2 and 180),
 contact text not null check(char_length(contact)<=180),
 purpose text not null check(purpose in ('sale','rent')),
 source text not null check(char_length(source)<=100),
 region text not null check(char_length(region)<=150),
 category text not null check(category in ('apartment','house','townhouse','land','commercial','rural','other','')),
 created_by_member uuid not null,
 assigned_member uuid,
 revision bigint not null,
 rule_index integer,
 created_at timestamptz not null default now(),
 foreign key(organization_id,created_by_member) references nucleo.organization_memberships(organization_id,id),
 foreign key(organization_id,assigned_member) references nucleo.organization_memberships(organization_id,id)
);
create index flow_leads_org_recent on nucleo.flow_leads(organization_id,created_at desc,id);
create index flow_leads_rotation on nucleo.flow_leads(organization_id,revision,rule_index) where assigned_member is not null;
alter table nucleo.flow_versions enable row level security;
alter table nucleo.flow_workspaces enable row level security;
alter table nucleo.flow_leads enable row level security;
revoke all on nucleo.flow_versions,nucleo.flow_workspaces,nucleo.flow_leads from public,anon,authenticated;

create function nucleo.flow_manager(p_org uuid)
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select nucleo.is_active_member(p_org) and exists(select 1 from nucleo.organization_memberships where organization_id=p_org and user_id=auth.uid() and state='active' and role_key in ('owner','administrator','manager')); $$;

create function nucleo.flow_validate(p_org uuid,p_rules jsonb)
returns void language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare r jsonb; t jsonb; seen uuid[]; mid uuid; w int;
begin
 if p_rules is null or jsonb_typeof(p_rules)<>'array' or octet_length(p_rules::text)>100000 then raise exception 'invalid rules' using errcode='22023';end if;
 for r in select value from jsonb_array_elements(p_rules) loop
  if jsonb_typeof(r)<>'object' or not (r ?& array['name','purpose','source','region','category','start','end','mode','targets'])
  or (r - array['name','purpose','source','region','category','start','end','mode','targets']) <> '{}'::jsonb
  or jsonb_typeof(r->'name') is distinct from 'string' or char_length(btrim(r->>'name')) not between 1 and 100
  or coalesce(r->>'purpose','?') not in ('all','sale','rent')
  or coalesce(r->>'category','?') not in ('','apartment','house','townhouse','land','commercial','rural','other')
  or jsonb_typeof(r->'source') is distinct from 'string' or char_length(r->>'source')>100
  or jsonb_typeof(r->'region') is distinct from 'string' or char_length(r->>'region')>150
  or jsonb_typeof(r->'start') is distinct from 'number' or coalesce(r->>'start','') !~ '^[0-9]{1,4}$'
  or jsonb_typeof(r->'end') is distinct from 'number' or coalesce(r->>'end','') !~ '^[0-9]{1,4}$'
  or coalesce(r->>'mode','?') not in ('round_robin','own','queue')
  or jsonb_typeof(r->'targets') is distinct from 'array' then raise exception 'invalid rule' using errcode='22023';end if;
  if (r->>'start')::int not between 0 and 1439 or (r->>'end')::int not between 0 and 1440 then raise exception 'invalid schedule' using errcode='22023';end if;
  if r->>'mode'='round_robin' and jsonb_array_length(r->'targets')=0 or r->>'mode'<>'round_robin' and jsonb_array_length(r->'targets')<>0 then raise exception 'invalid participants' using errcode='22023';end if;
  seen:='{}'::uuid[];
  for t in select value from jsonb_array_elements(r->'targets') loop
   if jsonb_typeof(t)<>'object' or not(t ?& array['id','weight']) or (t-array['id','weight'])<>'{}'::jsonb
   or coalesce(t->>'id','') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' or jsonb_typeof(t->'weight') is distinct from 'number' or coalesce(t->>'weight','') !~ '^[0-9]{1,3}$' then raise exception 'invalid participant' using errcode='22023';end if;
   mid:=(t->>'id')::uuid;w:=(t->>'weight')::int;
   if mid=any(seen) or w not between 1 and 100 or not exists(select 1 from nucleo.organization_memberships where organization_id=p_org and id=mid and state='active' and role_key in ('owner','administrator','manager','agent')) then raise exception 'participant unavailable' using errcode='22023';end if;
   seen:=array_append(seen,mid);
  end loop;
 end loop;
end $$;

create function public.nucleo_flow_snapshot(p_org uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare rev bigint;
begin
 if not nucleo.flow_manager(p_org) then raise exception 'workspace unavailable' using errcode='42501';end if;
 select revision into rev from nucleo.flow_workspaces where organization_id=p_org;
 return jsonb_build_object('revision',coalesce(rev,0),
 'rules',coalesce((select rules from nucleo.flow_versions where organization_id=p_org and revision=rev),'[]'::jsonb),
 'members',(select coalesce(jsonb_agg(jsonb_build_object('id',m.id,'name',coalesce(p.display_name,'Membro sem perfil'),'role',m.role_key) order by p.display_name,m.id),'[]'::jsonb) from nucleo.organization_memberships m left join nucleo.profiles p on p.user_id=m.user_id where m.organization_id=p_org and m.state='active' and m.role_key in ('owner','administrator','manager','agent')),
 'history',(select coalesce(jsonb_agg(to_jsonb(v) order by revision desc),'[]'::jsonb) from (select revision,activated_at from nucleo.flow_versions where organization_id=p_org order by revision desc limit 20) v),
 'leads',(select coalesce(jsonb_agg(to_jsonb(l) order by created_at desc,id),'[]'::jsonb) from (select l.id,l.name,l.purpose,l.source,l.region,l.assigned_member,l.revision,l.rule_index,l.created_at from nucleo.flow_leads l where l.organization_id=p_org order by l.created_at desc,l.id limit 30) l),
 'total',(select count(*) from nucleo.flow_leads where organization_id=p_org),
 'queued',(select count(*) from nucleo.flow_leads where organization_id=p_org and assigned_member is null));
end $$;

create function public.nucleo_flow_activate(p_org uuid,p_expected bigint,p_rules jsonb)
returns bigint language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare rev bigint;
begin
 if not nucleo.flow_manager(p_org) then raise exception 'workspace unavailable' using errcode='42501';end if;
 insert into nucleo.flow_workspaces(organization_id) values(p_org) on conflict do nothing;
 select revision into rev from nucleo.flow_workspaces where organization_id=p_org for update;
 if not nucleo.flow_manager(p_org) then raise exception 'workspace unavailable' using errcode='42501';end if;
 if rev is distinct from p_expected then raise exception 'stale revision' using errcode='22023';end if;
 perform nucleo.flow_validate(p_org,p_rules);
 insert into nucleo.flow_versions(organization_id,revision,rules,activated_by) values(p_org,rev+1,p_rules,auth.uid());
 update nucleo.flow_workspaces set revision=rev+1 where organization_id=p_org;
 return rev+1;
end $$;

-- Same deterministic routing for all ingress paths. Never invokes an AI model.
create function nucleo.flow_match(r jsonb,p_purpose text,p_source text,p_region text,p_category text,p_minute integer)
returns boolean language sql immutable set search_path=pg_catalog,nucleo
as $$ select (r->>'purpose' in ('all',p_purpose))
 and (r->>'source'='' or nucleo.public_fold(btrim(r->>'source'))=nucleo.public_fold(btrim(p_source)))
 and (r->>'region'='' or nucleo.public_fold(btrim(r->>'region'))=nucleo.public_fold(btrim(p_region)))
 and (r->>'category'='' or r->>'category'=p_category)
 and (case when (r->>'start')::int=(r->>'end')::int then true
 when (r->>'start')::int<(r->>'end')::int then p_minute >= (r->>'start')::int and p_minute < (r->>'end')::int
 else p_minute >= (r->>'start')::int or p_minute < (r->>'end')::int end); $$;

create function public.nucleo_flow_register_lead(p_org uuid,p_id uuid,p_name text,p_contact text,p_purpose text,p_source text,p_region text,p_category text)
returns jsonb language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare creator uuid; assigned uuid; rev bigint; rr jsonb; idx integer; rule jsonb; slot bigint; total bigint; minute_of_day integer; existing nucleo.flow_leads%rowtype;
begin
 if not nucleo.is_active_member(p_org) then raise exception 'workspace unavailable' using errcode='42501';end if;
 select id into creator from nucleo.organization_memberships where organization_id=p_org and user_id=auth.uid() and state='active' and role_key in ('owner','administrator','manager','agent');
 if creator is null then raise exception 'workspace unavailable' using errcode='42501';end if;
 if p_id is null or p_name is null or p_contact is null or p_purpose is null or p_source is null or p_region is null or p_category is null then raise exception 'invalid lead' using errcode='22023';end if;
 insert into nucleo.flow_workspaces(organization_id) values(p_org) on conflict do nothing;
 select revision into rev from nucleo.flow_workspaces where organization_id=p_org for update;
 if not nucleo.is_active_member(p_org) or not exists(select 1 from nucleo.organization_memberships where id=creator and state='active' and role_key in ('owner','administrator','manager','agent')) then raise exception 'workspace unavailable' using errcode='42501';end if;
 select * into existing from nucleo.flow_leads where id=p_id and organization_id=p_org and created_by_member=creator;
 if found then return jsonb_build_object('id',existing.id,'assigned_member',existing.assigned_member);end if;
 select rules into rr from nucleo.flow_versions where organization_id=p_org and revision=rev;
 minute_of_day:=extract(hour from timezone('America/Sao_Paulo',now()))::integer*60+extract(minute from timezone('America/Sao_Paulo',now()))::integer;
 select value,ordinality::int into rule,idx from jsonb_array_elements(coalesce(rr,'[]'::jsonb)) with ordinality where nucleo.flow_match(value,p_purpose,p_source,p_region,p_category,minute_of_day) order by ordinality limit 1;
 if rule->>'mode'='own' then assigned:=creator;
 elsif rule->>'mode'='round_robin' then
  select sum((t.value->>'weight')::int) into total from jsonb_array_elements(rule->'targets') t join nucleo.organization_memberships m on m.id=(t.value->>'id')::uuid and m.organization_id=p_org and m.state='active' and m.role_key in ('owner','administrator','manager','agent');
  if total>0 then
   select count(*)%total into slot from nucleo.flow_leads where organization_id=p_org and revision=rev and rule_index=idx and assigned_member is not null;
   select id into assigned from (select m.id,t.ordinality,sum((t.value->>'weight')::int) over(order by t.ordinality) as cumulative from jsonb_array_elements(rule->'targets') with ordinality t join nucleo.organization_memberships m on m.id=(t.value->>'id')::uuid and m.organization_id=p_org and m.state='active' and m.role_key in ('owner','administrator','manager','agent')) ranked where cumulative>slot order by ordinality limit 1;
  end if;
 end if;
 insert into nucleo.flow_leads(id,organization_id,name,contact,purpose,source,region,category,created_by_member,assigned_member,revision,rule_index) values(p_id,p_org,btrim(p_name),btrim(p_contact),p_purpose,btrim(p_source),btrim(p_region),p_category,creator,assigned,rev,idx);
 return jsonb_build_object('id',p_id,'assigned_member',assigned);
end $$;
create function public.nucleo_flow_claim_ai(p_org uuid)
returns boolean language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare n integer;
begin
 if not nucleo.flow_manager(p_org) then raise exception 'workspace unavailable' using errcode='42501';end if;
 insert into nucleo.flow_ai_throttle as t(organization_id,window_start,requests) values(p_org,clock_timestamp(),1)
 on conflict(organization_id) do update set
 window_start=case when t.window_start<=clock_timestamp()-interval '1 minute' then clock_timestamp() else t.window_start end,
 requests=case when t.window_start<=clock_timestamp()-interval '1 minute' then 1 else t.requests+1 end
 where t.window_start<=clock_timestamp()-interval '1 minute' or t.requests<6
 returning requests into n;
 return n is not null;
end $$;
revoke all on function public.nucleo_flow_claim_ai(uuid) from public,anon,authenticated;
grant execute on function public.nucleo_flow_claim_ai(uuid) to authenticated;
revoke all on function nucleo.flow_manager(uuid),nucleo.flow_validate(uuid,jsonb),nucleo.flow_match(jsonb,text,text,text,text,integer) from public,anon,authenticated;
revoke all on function public.nucleo_flow_snapshot(uuid),public.nucleo_flow_activate(uuid,bigint,jsonb),public.nucleo_flow_register_lead(uuid,uuid,text,text,text,text,text,text) from public,anon,authenticated;
grant execute on function public.nucleo_flow_snapshot(uuid),public.nucleo_flow_activate(uuid,bigint,jsonb),public.nucleo_flow_register_lead(uuid,uuid,text,text,text,text,text,text) to authenticated;
commit;
