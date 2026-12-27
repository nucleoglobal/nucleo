begin;
-- No connector is considered live until a later, provider-specific homologation.
create table nucleo.integration_access(
 organization_id uuid not null, member_id uuid not null, granted_by uuid not null references auth.users(id), granted_at timestamptz not null default now(),
 primary key(organization_id,member_id), foreign key(organization_id,member_id) references nucleo.organization_memberships(organization_id,id)
);
create table nucleo.integration_channels(
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references nucleo.organizations(id),
 provider text not null check(provider in ('zap','viva_real','imovelweb','chaves_na_mao','olx')),
 allow_staff_highlights boolean not null default false, created_at timestamptz not null default now(),
 unique(organization_id,provider), unique(organization_id,id)
);
create table nucleo.integration_tiers(
 organization_id uuid not null, channel_id uuid not null, kind text not null check(kind in ('standard','highlight','premium')),
 label text not null check(char_length(btrim(label)) between 1 and 80),
 slot_limit integer check(slot_limit is null or slot_limit>0),
 primary key(organization_id,channel_id,kind),
 foreign key(organization_id,channel_id) references nucleo.integration_channels(organization_id,id),
 check(kind='standard' or slot_limit is not null)
);
create table nucleo.integration_listing_plans(
 organization_id uuid not null, listing_id uuid not null, channel_id uuid not null, kind text not null,
 updated_by uuid not null references auth.users(id), updated_at timestamptz not null default clock_timestamp(),
 primary key(organization_id,listing_id,channel_id),
 foreign key(organization_id,listing_id) references nucleo.listings(organization_id,id),
 foreign key(organization_id,channel_id,kind) references nucleo.integration_tiers(organization_id,channel_id,kind)
);
create index integration_plan_capacity on nucleo.integration_listing_plans(organization_id,channel_id,kind);
create table nucleo.integration_events(
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references nucleo.organizations(id),
 actor_id uuid not null references auth.users(id), event text not null, target_id uuid, detail jsonb not null default '{}', occurred_at timestamptz not null default clock_timestamp()
);
create table nucleo.integration_import_batches(
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references nucleo.organizations(id), source text not null check(char_length(source) between 1 and 80),
 created_by uuid not null references auth.users(id), created_at timestamptz not null default clock_timestamp(),
 state text not null default 'preview' check(state in ('preview','committed','cancelled')), committed_at timestamptz, unique(organization_id,id)
);
create index integration_import_recent on nucleo.integration_import_batches(organization_id,created_at desc);
create table nucleo.integration_import_rows(
 batch_id uuid not null references nucleo.integration_import_batches(id), row_number integer not null check(row_number>0),
 payload jsonb not null, state text not null check(state in ('ready','invalid','duplicate','imported','failed')), message text not null default '', listing_id uuid references nucleo.listings(id),
 primary key(batch_id,row_number)
);
create table nucleo.integration_import_refs(
 organization_id uuid not null, source text not null, external_ref text not null, purpose text not null check(purpose in ('sale','rent')),
 listing_id uuid not null, primary key(organization_id,source,external_ref,purpose),
 foreign key(organization_id,listing_id) references nucleo.listings(organization_id,id)
);
alter table nucleo.integration_access enable row level security;
alter table nucleo.integration_channels enable row level security;
alter table nucleo.integration_tiers enable row level security;
alter table nucleo.integration_listing_plans enable row level security;
alter table nucleo.integration_events enable row level security;
alter table nucleo.integration_import_batches enable row level security;
alter table nucleo.integration_import_rows enable row level security;
alter table nucleo.integration_import_refs enable row level security;
revoke all on nucleo.integration_access,nucleo.integration_channels,nucleo.integration_tiers,nucleo.integration_listing_plans,nucleo.integration_events,nucleo.integration_import_batches,nucleo.integration_import_rows,nucleo.integration_import_refs from public,anon,authenticated;

create function nucleo.integration_manage(p_org uuid)
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select nucleo.is_active_member(p_org) and exists(select 1 from nucleo.organization_memberships m where m.organization_id=p_org and m.user_id=auth.uid() and m.state='active' and (m.role_key='owner' or (m.role_key='administrator' and exists(select 1 from nucleo.integration_access a where a.organization_id=p_org and a.member_id=m.id)))); $$;
create function nucleo.integration_lock(p_org uuid)
returns void language sql security definer set search_path=pg_catalog,nucleo
as $$ select pg_advisory_xact_lock(hashtextextended(p_org::text,28028)); $$;
-- Remove reservations when an imóvel exits availability. Lock listing first,
-- then organization, matching selection/publication to avoid a lock inversion.
create function nucleo.integration_release_unavailable()
returns trigger language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare removed integer;
begin
 perform nucleo.integration_lock(new.organization_id);
 delete from nucleo.integration_listing_plans p where p.organization_id=new.organization_id and p.listing_id=new.id;
 get diagnostics removed = row_count;
 if removed>0 and auth.uid() is not null then insert into nucleo.integration_events(organization_id,actor_id,event,target_id,detail) values(new.organization_id,auth.uid(),'plans_released_unavailable',new.id,jsonb_build_object('removed',removed));end if;
 return new;
end $$;
create trigger integration_release_unavailable after update of availability on nucleo.listings for each row when(old.availability is distinct from new.availability and new.availability<>'available') execute function nucleo.integration_release_unavailable();
create function nucleo.integration_revoke_access()
returns trigger language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin if new.role_key<>'administrator' or new.state<>'active' then delete from nucleo.integration_access where organization_id=new.organization_id and member_id=new.id;end if;return new;end $$;
create trigger integration_revoke_access after update of role_key,state on nucleo.organization_memberships for each row execute function nucleo.integration_revoke_access();
create function public.nucleo_integration_access_set(p_org uuid,p_member uuid,p_enabled boolean)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.is_org_owner(p_org) or p_enabled is null then raise exception 'integration access denied' using errcode='42501';end if;
 perform nucleo.integration_lock(p_org);
 if not nucleo.is_org_owner(p_org) or not exists(select 1 from nucleo.organization_memberships m where m.organization_id=p_org and m.id=p_member and m.role_key='administrator' and m.state='active') then raise exception 'integration access denied' using errcode='42501';end if;
 if p_enabled then insert into nucleo.integration_access values(p_org,p_member,auth.uid(),now()) on conflict(organization_id,member_id) do nothing;
 else delete from nucleo.integration_access where organization_id=p_org and member_id=p_member;end if;
 insert into nucleo.integration_events(organization_id,actor_id,event,target_id,detail) values(p_org,auth.uid(),'access_changed',p_member,jsonb_build_object('enabled',p_enabled));
end $$;
create function public.nucleo_integration_can_manage(p_org uuid)
returns boolean language sql stable security definer set search_path=pg_catalog,nucleo
as $$ select nucleo.integration_manage(p_org); $$;
create function public.nucleo_integration_snapshot(p_org uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.integration_manage(p_org) then raise exception 'integration denied' using errcode='42501';end if;
 return jsonb_build_object('owner',nucleo.is_org_owner(p_org),'channels',(select coalesce(jsonb_agg(jsonb_build_object('id',c.id,'provider',c.provider,'allow_staff_highlights',c.allow_staff_highlights,'tiers',(select coalesce(jsonb_agg(jsonb_build_object('kind',t.kind,'label',t.label,'slot_limit',t.slot_limit,'used',(select count(*) from nucleo.integration_listing_plans lp where lp.organization_id=p_org and lp.channel_id=c.id and lp.kind=t.kind)) order by case t.kind when 'standard' then 0 when 'highlight' then 1 else 2 end),'[]'::jsonb) from nucleo.integration_tiers t where t.organization_id=p_org and t.channel_id=c.id)) order by c.provider),'[]'::jsonb) from nucleo.integration_channels c where c.organization_id=p_org),
 'administrators',case when nucleo.is_org_owner(p_org) then (select coalesce(jsonb_agg(jsonb_build_object('id',m.id,'name',coalesce(p.display_name,'Administrador'),'enabled',exists(select 1 from nucleo.integration_access a where a.organization_id=p_org and a.member_id=m.id)) order by p.display_name),'[]'::jsonb) from nucleo.organization_memberships m left join nucleo.profiles p on p.user_id=m.user_id where m.organization_id=p_org and m.state='active' and m.role_key='administrator') else '[]'::jsonb end,
 'batches',(select coalesce(jsonb_agg(to_jsonb(x) order by x.created_at desc),'[]'::jsonb) from (select b.id,b.source,b.created_at,b.state,(select count(*) from nucleo.integration_import_rows r where r.batch_id=b.id) as total,(select count(*) from nucleo.integration_import_rows r where r.batch_id=b.id and r.state='imported') as imported from nucleo.integration_import_batches b where b.organization_id=p_org order by b.created_at desc limit 20) x));
end $$;
create function public.nucleo_integration_channel_save(p_org uuid,p_provider text,p_standard_label text,p_standard_limit integer,p_highlight_label text,p_highlight_limit integer,p_premium_label text,p_premium_limit integer,p_staff boolean)
returns uuid language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare cid uuid; item record; used_slots bigint;
begin
 if not nucleo.integration_manage(p_org) then raise exception 'integration denied' using errcode='42501';end if;
 perform nucleo.integration_lock(p_org);
 if not nucleo.integration_manage(p_org) then raise exception 'integration denied' using errcode='42501';end if;
 if p_provider is null or p_provider not in ('zap','viva_real','imovelweb','chaves_na_mao','olx') or p_staff is null or p_standard_label is null or char_length(btrim(p_standard_label)) not between 1 and 80 or (p_standard_limit is not null and p_standard_limit<=0) or (p_highlight_limit is not null and (p_highlight_limit<=0 or p_highlight_label is null or char_length(btrim(p_highlight_label)) not between 1 and 80)) or (p_premium_limit is not null and (p_premium_limit<=0 or p_premium_label is null or char_length(btrim(p_premium_label)) not between 1 and 80)) then raise exception 'invalid contract' using errcode='22023';end if;
 insert into nucleo.integration_channels(organization_id,provider,allow_staff_highlights) values(p_org,p_provider,p_staff)
 on conflict(organization_id,provider) do update set allow_staff_highlights=excluded.allow_staff_highlights returning id into cid;
 for item in select * from (values ('standard',p_standard_label,p_standard_limit),('highlight',p_highlight_label,p_highlight_limit),('premium',p_premium_label,p_premium_limit)) t(kind,label,quota)
 loop
  select count(*) into used_slots from nucleo.integration_listing_plans lp where lp.organization_id=p_org and lp.channel_id=cid and lp.kind=item.kind;
  if (item.quota is not null and used_slots>item.quota) or (item.kind<>'standard' and item.quota is null and used_slots>0) then raise exception 'existing planned slots exceed contract' using errcode='22023';end if;
  if item.kind='standard' or item.quota is not null then
   insert into nucleo.integration_tiers(organization_id,channel_id,kind,label,slot_limit) values(p_org,cid,item.kind,btrim(item.label),item.quota)
    on conflict(organization_id,channel_id,kind) do update set label=excluded.label,slot_limit=excluded.slot_limit;
  else delete from nucleo.integration_tiers t where t.organization_id=p_org and t.channel_id=cid and t.kind=item.kind;end if;
 end loop;
 insert into nucleo.integration_events(organization_id,actor_id,event,target_id) values(p_org,auth.uid(),'contract_configured',cid);
 return cid;
end $$;

create function public.nucleo_integration_listing_channels(p_listing uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare org uuid; allowed boolean;
begin
 if not nucleo.can_read_draft(p_listing) then raise exception 'listing denied' using errcode='42501';end if;
 select l.organization_id into org from nucleo.listings l where l.id=p_listing;
 allowed:=coalesce((public.nucleo_release_status(p_listing)->>'allowed')::boolean,false);
 return jsonb_build_object('can_select',allowed,'channels',(select coalesce(jsonb_agg(jsonb_build_object('id',c.id,'provider',c.provider,'selected',lp.kind,'tiers',(select coalesce(jsonb_agg(jsonb_build_object('kind',t.kind,'label',t.label,'slot_limit',t.slot_limit,'used',(select count(*) from nucleo.integration_listing_plans k where k.organization_id=org and k.channel_id=c.id and k.kind=t.kind),'selectable',t.kind='standard' or c.allow_staff_highlights or nucleo.integration_manage(org)) order by case t.kind when 'standard' then 0 when 'highlight' then 1 else 2 end),'[]'::jsonb) from nucleo.integration_tiers t where t.organization_id=org and t.channel_id=c.id)) order by c.provider),'[]'::jsonb) from nucleo.integration_channels c left join nucleo.integration_listing_plans lp on lp.organization_id=c.organization_id and lp.channel_id=c.id and lp.listing_id=p_listing where c.organization_id=org));
end $$;
create function public.nucleo_integration_listing_save(p_listing uuid,p_selections jsonb)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare org uuid; item jsonb; channel nucleo.integration_channels; tier nucleo.integration_tiers; used_slots bigint;
begin
 if not nucleo.can_read_draft(p_listing) then raise exception 'listing denied' using errcode='42501';end if;
 select l.organization_id into org from nucleo.listings l where l.id=p_listing for update;
 perform nucleo.integration_lock(org);
 if not nucleo.can_read_draft(p_listing) or not coalesce((public.nucleo_release_status(p_listing)->>'allowed')::boolean,false) then raise exception 'publication denied' using errcode='42501';end if;
 if p_selections is null or jsonb_typeof(p_selections)<>'array' or jsonb_array_length(p_selections)>5 then raise exception 'invalid channels' using errcode='22023';end if;
 if (select count(distinct x.value->>'channel_id') from jsonb_array_elements(p_selections) x(value))<>jsonb_array_length(p_selections) then raise exception 'duplicate channel' using errcode='22023';end if;
 for item in select value from jsonb_array_elements(p_selections) loop
  select c.* into channel from nucleo.integration_channels c where c.organization_id=org and c.id=(item->>'channel_id')::uuid;
  if not found then raise exception 'channel denied' using errcode='42501';end if;
  select t.* into tier from nucleo.integration_tiers t where t.organization_id=org and t.channel_id=channel.id and t.kind=item->>'kind';
  if not found then raise exception 'tier not contracted' using errcode='22023';end if;
  if tier.kind<>'standard' and not channel.allow_staff_highlights and not nucleo.integration_manage(org) and not exists(select 1 from nucleo.integration_listing_plans p where p.organization_id=org and p.listing_id=p_listing and p.channel_id=channel.id and p.kind=tier.kind) then raise exception 'highlight not allowed' using errcode='42501';end if;
  select count(*) into used_slots from nucleo.integration_listing_plans p where p.organization_id=org and p.channel_id=channel.id and p.kind=tier.kind and p.listing_id<>p_listing;
  if tier.slot_limit is not null and used_slots>=tier.slot_limit then raise exception 'contract quota exhausted' using errcode='22023';end if;
 end loop;
 delete from nucleo.integration_listing_plans p where p.organization_id=org and p.listing_id=p_listing;
 for item in select value from jsonb_array_elements(p_selections) loop
  insert into nucleo.integration_listing_plans(organization_id,listing_id,channel_id,kind,updated_by) values(org,p_listing,(item->>'channel_id')::uuid,item->>'kind',auth.uid());
 end loop;
 insert into nucleo.integration_events(organization_id,actor_id,event,target_id,detail) values(org,auth.uid(),'channels_planned',p_listing,p_selections);
end $$;

-- Submit the chosen channel plan and internal publication in one transaction.
-- It still uses the original publication permission and approval checks.
create function public.nucleo_integration_publish(p_listing uuid,p_selections jsonb)
returns text language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin
 perform public.nucleo_integration_listing_save(p_listing,p_selections);
 return public.nucleo_request_release(p_listing);
end $$;

create function public.nucleo_integration_import_preview(p_org uuid,p_source text,p_rows jsonb)
returns uuid language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare batch uuid; row_data jsonb; row_no integer:=0; row_state text; reason text; src text:=lower(btrim(p_source)); v_ref text; v_purpose text;
begin
 if not nucleo.integration_manage(p_org) then raise exception 'import denied' using errcode='42501';end if;
 if src is null or char_length(src) not between 1 and 80 or p_rows is null or jsonb_typeof(p_rows)<>'array' or jsonb_array_length(p_rows) not between 1 and 1000 or octet_length(p_rows::text)>5000000 then raise exception 'invalid import batch' using errcode='22023';end if;
 insert into nucleo.integration_import_batches(organization_id,source,created_by) values(p_org,src,auth.uid()) returning id into batch;
 for row_data in select value from jsonb_array_elements(p_rows) loop
  row_no:=row_no+1;row_state:='ready';reason:='';v_ref:=btrim(row_data->>'external_ref');v_purpose:=row_data->>'purpose';
  if jsonb_typeof(row_data)<>'object' or v_ref is null or char_length(v_ref) not between 1 and 160 or v_purpose is null or v_purpose not in ('sale','rent') or coalesce(row_data->>'category','') not in ('apartment','house','townhouse','land','commercial','rural','other') or char_length(btrim(coalesce(row_data->>'title',''))) not between 3 and 180 or coalesce(row_data->>'price_cents','') !~ '^[1-9][0-9]{0,15}$' or coalesce(row_data->>'error','')<>'' or coalesce(jsonb_typeof(row_data->'details'),'')<>'object' then
   row_state:='invalid';reason:=left(coalesce(nullif(row_data->>'error',''),'Campos obrigatórios inválidos ou incompletos.'),400);
  elsif (row_data->>'price_cents')::numeric>9007199254740991 then row_state:='invalid';reason:='Valor fora do intervalo permitido.';
  elsif exists(select 1 from nucleo.integration_import_refs x where x.organization_id=p_org and x.source=src and x.external_ref=v_ref and x.purpose=v_purpose) or exists(select 1 from nucleo.integration_import_rows r where r.batch_id=batch and r.state='ready' and r.payload->>'external_ref'=v_ref and r.payload->>'purpose'=v_purpose) then row_state:='duplicate';reason:='Referência externa já importada ou repetida no arquivo.';
  end if;
  insert into nucleo.integration_import_rows(batch_id,row_number,payload,state,message) values(batch,row_no,row_data,row_state,reason);
 end loop;
 insert into nucleo.integration_events(organization_id,actor_id,event,target_id) values(p_org,auth.uid(),'import_preview',batch);
 return batch;
end $$;
create function public.nucleo_integration_import_detail(p_org uuid,p_batch uuid,p_page integer)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.integration_manage(p_org) or not exists(select 1 from nucleo.integration_import_batches b where b.organization_id=p_org and b.id=p_batch) then raise exception 'import denied' using errcode='42501';end if;
 if p_page is null or p_page not between 1 and 1000 then raise exception 'invalid page' using errcode='22023';end if;
 return (select jsonb_build_object('id',b.id,'state',b.state,'source',b.source,'counts',(select jsonb_build_object('total',count(*),'ready',count(*) filter(where r.state='ready'),'invalid',count(*) filter(where r.state='invalid'),'duplicate',count(*) filter(where r.state='duplicate'),'imported',count(*) filter(where r.state='imported'),'failed',count(*) filter(where r.state='failed')) from nucleo.integration_import_rows r where r.batch_id=b.id),'rows',(select coalesce(jsonb_agg(to_jsonb(x) order by x.row_number),'[]'::jsonb) from (select r.row_number,r.payload->>'external_ref' as external_ref,r.payload->>'title' as title,r.state,r.message,r.listing_id from nucleo.integration_import_rows r where r.batch_id=b.id order by r.row_number offset (p_page-1)*25 limit 25) x)) from nucleo.integration_import_batches b where b.id=p_batch and b.organization_id=p_org);
end $$;
create function public.nucleo_integration_import_commit(p_org uuid,p_batch uuid)
returns jsonb language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare batch nucleo.integration_import_batches; item nucleo.integration_import_rows; lid uuid; ref text; use_purpose text; n integer:=0;
begin
 if not nucleo.integration_manage(p_org) then raise exception 'import denied' using errcode='42501';end if;
 perform nucleo.integration_lock(p_org);
 if not nucleo.integration_manage(p_org) then raise exception 'import denied' using errcode='42501';end if;
 select b.* into batch from nucleo.integration_import_batches b where b.organization_id=p_org and b.id=p_batch for update;
 if not found or batch.state='cancelled' then raise exception 'batch denied' using errcode='42501';end if;
 if batch.state='committed' then return public.nucleo_integration_import_detail(p_org,p_batch,1);end if;
 for item in select r.* from nucleo.integration_import_rows r where r.batch_id=p_batch and r.state='ready' order by r.row_number
 loop
  ref:=btrim(item.payload->>'external_ref');use_purpose:=item.payload->>'purpose';
  if exists(select 1 from nucleo.integration_import_refs x where x.organization_id=p_org and x.source=batch.source and x.external_ref=ref and x.purpose=use_purpose) then
   update nucleo.integration_import_rows set state='duplicate',message='Referência já importada.' where batch_id=p_batch and row_number=item.row_number;
  else
   begin
    lid:=public.nucleo_create_complete_intake(p_org,item.payload->>'category',use_purpose,item.payload->>'title',(item.payload->>'price_cents')::bigint,item.payload->'details');
    insert into nucleo.integration_import_refs(organization_id,source,external_ref,purpose,listing_id) values(p_org,batch.source,ref,use_purpose,lid);
    update nucleo.integration_import_rows set state='imported',listing_id=lid,message='' where batch_id=p_batch and row_number=item.row_number;
    n:=n+1;
   exception when insufficient_privilege then raise; when data_exception or integrity_constraint_violation then
    update nucleo.integration_import_rows set state='failed',message='Dados rejeitados pela validação da ficha. Corrija o arquivo e importe novamente.' where batch_id=p_batch and row_number=item.row_number;
   end;
  end if;
 end loop;
 update nucleo.integration_import_batches set state='committed',committed_at=clock_timestamp() where id=p_batch;
 insert into nucleo.integration_events(organization_id,actor_id,event,target_id,detail) values(p_org,auth.uid(),'import_committed',p_batch,jsonb_build_object('imported',n));
 return public.nucleo_integration_import_detail(p_org,p_batch,1);
end $$;
create function public.nucleo_integration_import_cancel(p_org uuid,p_batch uuid)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin
 if not nucleo.integration_manage(p_org) then raise exception 'import denied' using errcode='42501';end if;
 perform nucleo.integration_lock(p_org);
 if not nucleo.integration_manage(p_org) then raise exception 'import denied' using errcode='42501';end if;
 update nucleo.integration_import_batches b set state='cancelled' where b.organization_id=p_org and b.id=p_batch and b.state='preview';
 if not found then raise exception 'batch denied' using errcode='42501';end if;
 insert into nucleo.integration_events(organization_id,actor_id,event,target_id) values(p_org,auth.uid(),'import_cancelled',p_batch);
end $$;
revoke all on function nucleo.integration_manage(uuid),nucleo.integration_lock(uuid),nucleo.integration_revoke_access(),nucleo.integration_release_unavailable() from public,anon,authenticated;
revoke all on function public.nucleo_integration_access_set(uuid,uuid,boolean),public.nucleo_integration_can_manage(uuid),public.nucleo_integration_snapshot(uuid),public.nucleo_integration_channel_save(uuid,text,text,integer,text,integer,text,integer,boolean),public.nucleo_integration_listing_channels(uuid),public.nucleo_integration_listing_save(uuid,jsonb),public.nucleo_integration_publish(uuid,jsonb),public.nucleo_integration_import_preview(uuid,text,jsonb),public.nucleo_integration_import_detail(uuid,uuid,integer),public.nucleo_integration_import_commit(uuid,uuid),public.nucleo_integration_import_cancel(uuid,uuid) from public,anon,authenticated;
grant execute on function public.nucleo_integration_access_set(uuid,uuid,boolean),public.nucleo_integration_can_manage(uuid),public.nucleo_integration_snapshot(uuid),public.nucleo_integration_channel_save(uuid,text,text,integer,text,integer,text,integer,boolean),public.nucleo_integration_listing_channels(uuid),public.nucleo_integration_listing_save(uuid,jsonb),public.nucleo_integration_publish(uuid,jsonb),public.nucleo_integration_import_preview(uuid,text,jsonb),public.nucleo_integration_import_detail(uuid,uuid,integer),public.nucleo_integration_import_commit(uuid,uuid),public.nucleo_integration_import_cancel(uuid,uuid) to authenticated;
commit;
