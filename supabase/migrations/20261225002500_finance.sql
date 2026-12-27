begin;
-- Financial access is separate from commercial supervision. Only the owner grants it.
create table nucleo.finance_access(
 organization_id uuid not null,
 member_id uuid not null,
 role_key text not null check(role_key in ('administrator','manager')),
 access_level text not null check(access_level in ('view','manage')),
 granted_by uuid not null references auth.users(id),
 granted_at timestamptz not null default clock_timestamp(),
 primary key(organization_id,member_id),
 foreign key(organization_id,member_id) references nucleo.organization_memberships(organization_id,id),
 check(role_key<>'manager' or access_level='view')
);
create table nucleo.finance_rules(
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references nucleo.organizations(id),
 name text not null check(char_length(btrim(name)) between 1 and 120),
 purpose text not null check(purpose in ('sale','rent')),
 property_origin text not null check(property_origin in ('internal','external')),
 gross_rate_bps int check(gross_rate_bps between 1 and 10000),
 tax_bps int not null check(tax_bps between 0 and 10000),
 expense_bps int not null check(expense_bps between 0 and 10000),
 seller_bps int not null check(seller_bps between 0 and 10000),
 captor_bps int not null check(captor_bps between 0 and 10000),
 referrer_bps int not null check(referrer_bps between 0 and 10000),
 manager_bps int not null check(manager_bps between 0 and 10000),
 director_bps int not null check(director_bps between 0 and 10000),
 active boolean not null default true,
 created_by uuid not null references auth.users(id),
 created_at timestamptz not null default clock_timestamp(),
 unique(organization_id,id),
 check(tax_bps+expense_bps<=10000),
 check(seller_bps+captor_bps+referrer_bps+manager_bps+director_bps<=10000)
);
alter table nucleo.commercial_deals add constraint commercial_deals_org_id_unique unique(organization_id,id);
create table nucleo.finance_entries(
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null,
 deal_id uuid not null,
 rule_id uuid not null,
 rule_snapshot jsonb not null,
 property_title text not null,
 purpose text not null check(purpose in ('sale','rent')),
 property_origin text not null check(property_origin in ('internal','external')),
 deal_cents bigint not null check(deal_cents>0),
 closed_on date not null,
 team_id uuid,
 responsible_id uuid,
 gross_cents bigint not null check(gross_cents between 1 and 999999999999),
 tax_cents bigint not null check(tax_cents>=0),
 expense_cents bigint not null check(expense_cents>=0),
 company_cents bigint not null check(company_cents>=0),
 allocated_cents bigint not null check(allocated_cents>=0),
 state text not null default 'approved' check(state in ('approved','voided')),
 approved_by uuid not null references auth.users(id),
 approved_at timestamptz not null default clock_timestamp(),
 voided_by uuid references auth.users(id),
 voided_at timestamptz,
 void_reason text,
 unique(organization_id,id),
 foreign key(organization_id,deal_id) references nucleo.commercial_deals(organization_id,id),
 foreign key(organization_id,rule_id) references nucleo.finance_rules(organization_id,id),
 foreign key(organization_id,team_id) references nucleo.organization_teams(organization_id,id),
 foreign key(organization_id,responsible_id) references nucleo.organization_memberships(organization_id,id),
 check(gross_cents=tax_cents+expense_cents+allocated_cents+company_cents),
 check((state='approved' and voided_at is null and voided_by is null and void_reason is null) or (state='voided' and voided_at is not null and voided_by is not null and char_length(btrim(void_reason))>=3))
);
create unique index finance_one_active_per_deal on nucleo.finance_entries(organization_id,deal_id) where state='approved';
create index finance_entries_period on nucleo.finance_entries(organization_id,closed_on desc,id);
create table nucleo.finance_allocations(
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null,
 entry_id uuid not null,
 member_id uuid not null,
 participant_team_id uuid,
 participant_role text not null check(participant_role in ('seller','captor','referrer','manager','director')),
 amount_cents bigint not null check(amount_cents>=0),
 rate_bps int not null check(rate_bps between 1 and 10000),
 unique(entry_id,participant_role),
 unique(organization_id,entry_id,id),
 foreign key(organization_id,entry_id) references nucleo.finance_entries(organization_id,id),
 foreign key(organization_id,member_id) references nucleo.organization_memberships(organization_id,id),
 foreign key(organization_id,participant_team_id) references nucleo.organization_teams(organization_id,id)
);
create index finance_allocations_member on nucleo.finance_allocations(organization_id,member_id,entry_id);
create table nucleo.finance_movements(
 id uuid primary key,
 organization_id uuid not null,
 entry_id uuid not null,
 allocation_id uuid,
 kind text not null check(kind in ('receipt','payment')),
 amount_cents bigint not null check(amount_cents between 1 and 999999999999),
 occurred_on date not null,
 note text not null default '' check(char_length(note)<=500),
 created_by uuid not null references auth.users(id),
 created_at timestamptz not null default clock_timestamp(),
 reversed_by uuid references auth.users(id),
 reversed_at timestamptz,
 reversal_reason text,
 foreign key(organization_id,entry_id) references nucleo.finance_entries(organization_id,id),
 foreign key(organization_id,entry_id,allocation_id) references nucleo.finance_allocations(organization_id,entry_id,id),
 check((kind='receipt' and allocation_id is null) or (kind='payment' and allocation_id is not null)),
 check((reversed_at is null and reversed_by is null and reversal_reason is null) or (reversed_at is not null and reversed_by is not null and char_length(btrim(reversal_reason))>=3))
);
create index finance_movements_entry on nucleo.finance_movements(organization_id,entry_id,occurred_on desc,id);
create table nucleo.finance_audit(
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references nucleo.organizations(id),
 actor_id uuid not null references auth.users(id),
 event text not null,
 subject_id uuid not null,
 data jsonb not null,
 occurred_at timestamptz not null default clock_timestamp()
);
alter table nucleo.finance_access enable row level security;
alter table nucleo.finance_rules enable row level security;
alter table nucleo.finance_entries enable row level security;
alter table nucleo.finance_allocations enable row level security;
alter table nucleo.finance_movements enable row level security;
alter table nucleo.finance_audit enable row level security;
revoke all on nucleo.finance_access,nucleo.finance_rules,nucleo.finance_entries,nucleo.finance_allocations,nucleo.finance_movements,nucleo.finance_audit from public,anon,authenticated;

create function nucleo.finance_revoke_on_membership_change()
returns trigger language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin
 if new.role_key is distinct from old.role_key or new.state is distinct from old.state then
  delete from nucleo.finance_access a where a.organization_id=old.organization_id and a.member_id=old.id;
 end if;
 return new;
end $$;
create trigger finance_membership_revoke after update of role_key,state on nucleo.organization_memberships for each row execute function nucleo.finance_revoke_on_membership_change();

create function nucleo.finance_level(p_org uuid)
returns text language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare m nucleo.organization_memberships; delegated text;
begin
 m:=nucleo.crm_member(p_org);
 if m.id is null then return 'none';end if;
 if m.role_key='owner' then return 'manage';end if;
 select a.access_level into delegated from nucleo.finance_access a where a.organization_id=p_org and a.member_id=m.id and a.role_key=m.role_key;
 if m.role_key='administrator' and delegated in ('manage','view') then return delegated;end if;
 if m.role_key='manager' and delegated='view' then return 'team';end if;
 return 'mine';
end $$;
create function nucleo.finance_lock_manage(p_org uuid)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin
 if nucleo.finance_level(p_org)<>'manage' then raise exception 'finance denied' using errcode='42501';end if;
 perform nucleo.lock_flow_org(p_org);
 if nucleo.finance_level(p_org)<>'manage' then raise exception 'finance denied' using errcode='42501';end if;
end $$;
create function nucleo.finance_rate(p_amount bigint,p_bps int)
returns bigint language sql immutable set search_path=pg_catalog
as $$ select round(p_amount::numeric*p_bps::numeric/10000)::bigint $$;
create function nucleo.finance_calculate(p_gross bigint,p_rule nucleo.finance_rules)
returns jsonb language plpgsql immutable set search_path=pg_catalog,nucleo
as $$
declare taxes bigint; expenses bigint; net bigint; seller bigint; captor bigint; referrer bigint; manager_share bigint; director_share bigint; allocated bigint;
begin
 if p_gross is null or p_gross not between 1 and 999999999999 then raise exception 'invalid commission' using errcode='22023';end if;
 taxes:=nucleo.finance_rate(p_gross,p_rule.tax_bps);
 -- Independently rounded deductions cannot exceed the gross amount.
 expenses:=least(p_gross-taxes,nucleo.finance_rate(p_gross,p_rule.expense_bps));
 net:=p_gross-taxes-expenses;
 -- Each share rounded down in cents; residual is credited to the company, never overspent.
 seller:=floor(net::numeric*p_rule.seller_bps/10000)::bigint;
 captor:=floor(net::numeric*p_rule.captor_bps/10000)::bigint;
 referrer:=floor(net::numeric*p_rule.referrer_bps/10000)::bigint;
 manager_share:=floor(net::numeric*p_rule.manager_bps/10000)::bigint;
 director_share:=floor(net::numeric*p_rule.director_bps/10000)::bigint;
 allocated:=seller+captor+referrer+manager_share+director_share;
 return jsonb_build_object('gross',p_gross,'tax',taxes,'expense',expenses,'net',net,'seller',seller,'captor',captor,'referrer',referrer,'manager',manager_share,'director',director_share,'allocated',allocated,'company',net-allocated);
end $$;

create function public.nucleo_finance_access_set(p_org uuid,p_member uuid,p_level text)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare m nucleo.organization_memberships; target_member nucleo.organization_memberships;
begin
 m:=nucleo.crm_member(p_org);
 if m.role_key is distinct from 'owner' then raise exception 'owner required' using errcode='42501';end if;
 perform nucleo.lock_flow_org(p_org);m:=nucleo.crm_member(p_org);
 select x.* into target_member from nucleo.organization_memberships x where x.organization_id=p_org and x.id=p_member and x.state='active';
 if m.role_key is distinct from 'owner' or target_member.id is null or target_member.role_key not in ('administrator','manager') or p_level is null or p_level not in ('none','view','manage') or (target_member.role_key='manager' and p_level='manage') then raise exception 'access denied' using errcode='42501';end if;
 if p_level='none' then delete from nucleo.finance_access a where a.organization_id=p_org and a.member_id=p_member;
 else insert into nucleo.finance_access(organization_id,member_id,role_key,access_level,granted_by) values(p_org,p_member,target_member.role_key,p_level,auth.uid()) on conflict(organization_id,member_id) do update set role_key=excluded.role_key,access_level=excluded.access_level,granted_by=excluded.granted_by,granted_at=clock_timestamp();
 end if;
 insert into nucleo.finance_audit(organization_id,actor_id,event,subject_id,data) values(p_org,auth.uid(),'access',p_member,jsonb_build_object('level',p_level));
end $$;

create function public.nucleo_finance_rule_create(p_org uuid,p_name text,p_purpose text,p_origin text,p_gross_rate int,p_tax int,p_expense int,p_seller int,p_captor int,p_referrer int,p_manager int,p_director int)
returns uuid language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare rid uuid;
begin
 perform nucleo.finance_lock_manage(p_org);
 insert into nucleo.finance_rules(organization_id,name,purpose,property_origin,gross_rate_bps,tax_bps,expense_bps,seller_bps,captor_bps,referrer_bps,manager_bps,director_bps,created_by)
 values(p_org,btrim(p_name),p_purpose,p_origin,p_gross_rate,p_tax,p_expense,p_seller,p_captor,p_referrer,p_manager,p_director,auth.uid()) returning id into rid;
 insert into nucleo.finance_audit(organization_id,actor_id,event,subject_id,data) values(p_org,auth.uid(),'rule_created',rid,jsonb_build_object('name',btrim(p_name)));
 return rid;
end $$;
create function public.nucleo_finance_rule_archive(p_org uuid,p_rule uuid)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin
 perform nucleo.finance_lock_manage(p_org);
 update nucleo.finance_rules r set active=false where r.organization_id=p_org and r.id=p_rule and r.active;
 if not found then raise exception 'rule unavailable' using errcode='22023';end if;
 insert into nucleo.finance_audit(organization_id,actor_id,event,subject_id,data) values(p_org,auth.uid(),'rule_archived',p_rule,'{}'::jsonb);
end $$;

-- Finalize explicitly, with a versioned rule and named recipients. No automatic accounting on a CRM stage.
create function public.nucleo_finance_approve(p_org uuid,p_deal uuid,p_revision bigint,p_rule uuid,p_gross bigint,p_recipients jsonb)
returns uuid language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare d nucleo.commercial_deals; r nucleo.finance_rules; l nucleo.flow_leads; amounts jsonb; eid uuid; role_name text; rate int; recipient uuid; recipient_row nucleo.organization_memberships;
begin
 perform nucleo.finance_lock_manage(p_org);
 select x.* into d from nucleo.commercial_deals x where x.organization_id=p_org and x.id=p_deal for update;
 select x.* into r from nucleo.finance_rules x where x.organization_id=p_org and x.id=p_rule and x.active;
 if d.id is null or d.state<>'closed' or d.revision is distinct from p_revision or r.id is null or r.purpose<>d.purpose or r.property_origin<>d.property_origin then raise exception 'deal or rule unavailable' using errcode='22023';end if;
 if exists(select 1 from nucleo.finance_entries e where e.organization_id=p_org and e.deal_id=d.id and e.state='approved') then raise exception 'already approved' using errcode='22023';end if;
 if p_recipients is null or jsonb_typeof(p_recipients)<>'object' or (p_recipients-array['seller','captor','referrer','manager','director'])<>'{}'::jsonb then raise exception 'invalid recipients' using errcode='22023';end if;
 amounts:=nucleo.finance_calculate(p_gross,r);
 select fl.* into l from nucleo.flow_leads fl where fl.organization_id=p_org and fl.id=d.lead_id;
 insert into nucleo.finance_entries(organization_id,deal_id,rule_id,rule_snapshot,property_title,purpose,property_origin,deal_cents,closed_on,team_id,responsible_id,gross_cents,tax_cents,expense_cents,company_cents,allocated_cents,approved_by)
 values(p_org,d.id,r.id,to_jsonb(r),d.listing_title,d.purpose,d.property_origin,d.final_cents,d.closed_on,l.team_id,coalesce(l.crm_responsible_member,l.assigned_member),p_gross,(amounts->>'tax')::bigint,(amounts->>'expense')::bigint,(amounts->>'company')::bigint,(amounts->>'allocated')::bigint,auth.uid()) returning id into eid;
 foreach role_name in array array['seller','captor','referrer','manager','director'] loop
  rate:=case role_name when 'seller' then r.seller_bps when 'captor' then r.captor_bps when 'referrer' then r.referrer_bps when 'manager' then r.manager_bps else r.director_bps end;
  if rate>0 then
   if coalesce(p_recipients->>role_name,'') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then raise exception 'recipient required' using errcode='22023';end if;
   recipient:=(p_recipients->>role_name)::uuid;
   select x.* into recipient_row from nucleo.organization_memberships x where x.organization_id=p_org and x.id=recipient and x.state='active' and x.role_key in ('owner','administrator','manager','agent');
   if recipient_row.id is null then raise exception 'recipient unavailable' using errcode='42501';end if;
   insert into nucleo.finance_allocations(organization_id,entry_id,member_id,participant_team_id,participant_role,amount_cents,rate_bps) values(p_org,eid,recipient,nucleo.flow_member_team(p_org,recipient),role_name,(amounts->>role_name)::bigint,rate);
  elsif p_recipients ? role_name then raise exception 'unexpected recipient' using errcode='22023';
  end if;
 end loop;
 insert into nucleo.finance_audit(organization_id,actor_id,event,subject_id,data) values(p_org,auth.uid(),'approved',eid,amounts||jsonb_build_object('recipients',p_recipients,'rule_id',p_rule));
 return eid;
end $$;

-- Prevent reopening or changing the source closing while a financial approval is active.
create function nucleo.finance_protect_deal()
returns trigger language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin
 if (new.state is distinct from old.state or new.final_cents is distinct from old.final_cents or new.closed_on is distinct from old.closed_on)
 and exists(select 1 from nucleo.finance_entries e where e.deal_id=old.id and e.organization_id=old.organization_id and e.state='approved') then raise exception 'void financial approval first' using errcode='22023';end if;
 return new;
end $$;
create trigger finance_protect_closed_deal before update of state,final_cents,closed_on on nucleo.commercial_deals for each row execute function nucleo.finance_protect_deal();

create function public.nucleo_finance_movement(p_org uuid,p_entry uuid,p_id uuid,p_kind text,p_allocation uuid,p_amount bigint,p_date date,p_note text)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare e nucleo.finance_entries; a nucleo.finance_allocations; existing nucleo.finance_movements; target_cents bigint; posted_cents bigint;
begin
 perform nucleo.finance_lock_manage(p_org);
 select x.* into e from nucleo.finance_entries x where x.id=p_entry and x.organization_id=p_org and x.state='approved' for update;
 if e.id is null or p_id is null or p_kind is null or p_kind not in ('receipt','payment') or p_amount is null or p_amount not between 1 and 999999999999 or p_date is null or not isfinite(p_date) or p_date>timezone('America/Sao_Paulo',now())::date or p_note is null or char_length(p_note)>500 then raise exception 'invalid movement' using errcode='22023';end if;
 select x.* into existing from nucleo.finance_movements x where x.organization_id=p_org and x.id=p_id and x.entry_id=e.id;
 if existing.id is not null then
  if existing.kind is distinct from p_kind or existing.allocation_id is distinct from p_allocation or existing.amount_cents is distinct from p_amount or existing.occurred_on is distinct from p_date or existing.note is distinct from p_note then raise exception 'movement request already used' using errcode='22023';end if;
  return;
 end if;
 if p_kind='receipt' then
  if p_allocation is not null then raise exception 'invalid receipt' using errcode='22023';end if;
  target_cents:=e.gross_cents;
 else
  select x.* into a from nucleo.finance_allocations x where x.organization_id=p_org and x.entry_id=e.id and x.id=p_allocation;
  if a.id is null then raise exception 'allocation unavailable' using errcode='42501';end if;
  target_cents:=a.amount_cents;
 end if;
 select coalesce(sum(x.amount_cents),0) into posted_cents from nucleo.finance_movements x where x.organization_id=p_org and x.entry_id=e.id and x.kind=p_kind and x.allocation_id is not distinct from p_allocation and x.reversed_at is null;
 if p_amount>target_cents-posted_cents then raise exception 'exceeds outstanding amount' using errcode='22023';end if;
 insert into nucleo.finance_movements(id,organization_id,entry_id,allocation_id,kind,amount_cents,occurred_on,note,created_by) values(p_id,p_org,e.id,p_allocation,p_kind,p_amount,p_date,p_note,auth.uid());
 insert into nucleo.finance_audit(organization_id,actor_id,event,subject_id,data) values(p_org,auth.uid(),p_kind,p_id,jsonb_build_object('entry_id',e.id,'amount',p_amount));
end $$;
create function public.nucleo_finance_reverse(p_org uuid,p_movement uuid,p_reason text)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin
 perform nucleo.finance_lock_manage(p_org);
 if p_reason is null or char_length(btrim(p_reason)) not between 3 and 500 then raise exception 'reason required' using errcode='22023';end if;
 update nucleo.finance_movements x set reversed_at=clock_timestamp(),reversed_by=auth.uid(),reversal_reason=btrim(p_reason) where x.organization_id=p_org and x.id=p_movement and x.reversed_at is null;
 if not found then raise exception 'movement unavailable' using errcode='22023';end if;
 insert into nucleo.finance_audit(organization_id,actor_id,event,subject_id,data) values(p_org,auth.uid(),'movement_reversed',p_movement,jsonb_build_object('reason',btrim(p_reason)));
end $$;
create function public.nucleo_finance_void(p_org uuid,p_entry uuid,p_reason text)
returns void language plpgsql security definer set search_path=pg_catalog,nucleo
as $$ begin
 perform nucleo.finance_lock_manage(p_org);
 if p_reason is null or char_length(btrim(p_reason)) not between 3 and 500 then raise exception 'reason required' using errcode='22023';end if;
 if exists(select 1 from nucleo.finance_movements x where x.organization_id=p_org and x.entry_id=p_entry and x.reversed_at is null) then raise exception 'reverse active movements first' using errcode='22023';end if;
 update nucleo.finance_entries x set state='voided',voided_at=clock_timestamp(),voided_by=auth.uid(),void_reason=btrim(p_reason) where x.organization_id=p_org and x.id=p_entry and x.state='approved';
 if not found then raise exception 'entry unavailable' using errcode='22023';end if;
 insert into nucleo.finance_audit(organization_id,actor_id,event,subject_id,data) values(p_org,auth.uid(),'approval_voided',p_entry,jsonb_build_object('reason',btrim(p_reason)));
end $$;

create function public.nucleo_finance_snapshot(p_org uuid,p_view text,p_filter text,p_page int,p_month date,p_query text)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare m nucleo.organization_memberships; access_mode text; chosen_view text; result jsonb;
begin
 m:=nucleo.crm_member(p_org);access_mode:=nucleo.finance_level(p_org);
 if m.id is null or access_mode='none' then raise exception 'finance denied' using errcode='42501';end if;
 chosen_view:=coalesce(nullif(p_view,''),case when access_mode in ('manage','view') then 'organization' when access_mode='team' then 'team' else 'mine' end);
 if chosen_view not in ('organization','team','mine') or (chosen_view='organization' and access_mode not in ('manage','view')) or (chosen_view='team' and access_mode<>'team') then raise exception 'finance scope denied' using errcode='42501';end if;
 if p_filter is null or p_filter not in ('all','pending','receipts','payments','settings') or p_page is null or p_page not between 1 and 1000000 or p_query is null or char_length(p_query)>200 or (p_month is not null and (not isfinite(p_month) or extract(day from p_month)<>1)) then raise exception 'invalid filters' using errcode='22023';end if;
 if chosen_view<>'organization' and p_filter not in ('all','payments') then p_filter:='all';end if;
 if chosen_view='organization' then
  result:=(with movement_totals as (
   select x.entry_id,coalesce(sum(x.amount_cents) filter(where x.kind='receipt'),0) as received,coalesce(sum(x.amount_cents) filter(where x.kind='payment'),0) as paid
   from nucleo.finance_movements x where x.organization_id=p_org and x.reversed_at is null group by x.entry_id
  ), data_rows as (
   select d.id,d.listing_title,d.reference_code,d.purpose,d.property_origin,d.final_cents,d.closed_on,d.revision,
    e.id as entry_id,e.gross_cents,e.tax_cents,e.expense_cents,e.company_cents,e.allocated_cents,
    coalesce(mt.received,0) as received,coalesce(mt.paid,0) as paid
   from nucleo.commercial_deals d left join nucleo.finance_entries e on e.organization_id=d.organization_id and e.deal_id=d.id and e.state='approved'
   left join movement_totals mt on mt.entry_id=e.id where d.organization_id=p_org and d.state='closed' and (p_month is null or (d.closed_on>=p_month and d.closed_on<p_month+interval '1 month'))
  ), filtered as (
   select x.* from data_rows x where (p_filter='all' or (p_filter='pending' and x.entry_id is null) or (p_filter='receipts' and x.entry_id is not null and x.received<x.gross_cents) or (p_filter='payments' and x.entry_id is not null and x.paid<x.allocated_cents)) and (btrim(p_query)='' or position(nucleo.public_fold(btrim(p_query)) in nucleo.public_fold(x.listing_title||' '||coalesce(x.reference_code,'')))>0)
  ), pg as (select f.* from filtered f order by f.closed_on desc,f.id offset (p_page-1)*30 limit 30)
  select jsonb_build_object('total',(select count(*) from filtered),'items',(select coalesce(jsonb_agg(to_jsonb(pg) order by pg.closed_on desc,pg.id),'[]'::jsonb) from pg),
   'counts',jsonb_build_object('all',count(*),'pending',count(*) filter(where x.entry_id is null),'receipts',count(*) filter(where x.entry_id is not null and x.received<x.gross_cents),'payments',count(*) filter(where x.entry_id is not null and x.paid<x.allocated_cents)),
   'metrics',jsonb_build_object('vgv',coalesce(sum(x.final_cents) filter(where x.purpose='sale'),0),'rent',coalesce(sum(x.final_cents) filter(where x.purpose='rent'),0),'gross',coalesce(sum(x.gross_cents),0),'company',coalesce(sum(x.company_cents),0),'receivable',coalesce(sum(x.gross_cents-x.received),0),'payable',coalesce(sum(x.allocated_cents-x.paid),0),'received',coalesce(sum(x.received),0),'paid',coalesce(sum(x.paid),0)))
   from data_rows x);
  if p_filter='settings' then
   result:=result||jsonb_build_object('rules',(select coalesce(jsonb_agg(to_jsonb(r) order by r.active desc,r.created_at desc,r.id),'[]'::jsonb) from (select x.id,x.name,x.purpose,x.property_origin,x.gross_rate_bps,x.tax_bps,x.expense_bps,x.seller_bps,x.captor_bps,x.referrer_bps,x.manager_bps,x.director_bps,x.active,x.created_at from nucleo.finance_rules x where x.organization_id=p_org) r),
    'access_members',case when m.role_key='owner' then (select coalesce(jsonb_agg(to_jsonb(x) order by x.name,x.id),'[]'::jsonb) from (select t.id,t.role_key,coalesce(pr.display_name,'Membro') as name,coalesce(a.access_level,'none') as access_level from nucleo.organization_memberships t left join nucleo.profiles pr on pr.user_id=t.user_id left join nucleo.finance_access a on a.organization_id=t.organization_id and a.member_id=t.id and a.role_key=t.role_key where t.organization_id=p_org and t.state='active' and t.role_key in ('administrator','manager')) x) else '[]'::jsonb end);
  end if;
 else
  result:=(with visible as (
   select a.id,a.participant_role,a.amount_cents,e.closed_on,e.purpose,e.property_origin,
     case when nucleo.crm_visible(l,m) then e.property_title else 'Negócio '||left(e.deal_id::text,8) end as property_title,
     case when chosen_view='team' then coalesce(pr.display_name,'Membro') else null end as member_name,
     coalesce((select sum(x.amount_cents) from nucleo.finance_movements x where x.organization_id=p_org and x.entry_id=e.id and x.allocation_id=a.id and x.kind='payment' and x.reversed_at is null),0) as paid
   from nucleo.finance_allocations a join nucleo.finance_entries e on e.organization_id=a.organization_id and e.id=a.entry_id and e.state='approved'
   join nucleo.commercial_deals d on d.organization_id=e.organization_id and d.id=e.deal_id
   join nucleo.flow_leads l on l.organization_id=d.organization_id and l.id=d.lead_id
   join nucleo.organization_memberships t on t.organization_id=a.organization_id and t.id=a.member_id
   left join nucleo.profiles pr on pr.user_id=t.user_id
   where a.organization_id=p_org and (p_month is null or (e.closed_on>=p_month and e.closed_on<p_month+interval '1 month')) and ((chosen_view='mine' and a.member_id=m.id) or (chosen_view='team' and nucleo.crm_team_access(p_org,a.participant_team_id)))
  ), filtered as (select v.* from visible v where (p_filter='all' or (p_filter='payments' and v.paid<v.amount_cents)) and (btrim(p_query)='' or position(nucleo.public_fold(btrim(p_query)) in nucleo.public_fold(v.property_title||' '||coalesce(v.member_name,'')))>0)),
  pg as(select f.* from filtered f order by f.closed_on desc,f.id offset (p_page-1)*30 limit 30)
  select jsonb_build_object('total',(select count(*) from filtered),'payouts',(select coalesce(jsonb_agg(to_jsonb(pg) order by pg.closed_on desc,pg.id),'[]'::jsonb) from pg),
   'counts',jsonb_build_object('all',count(*),'payments',count(*) filter(where v.paid<v.amount_cents)),
   'metrics',jsonb_build_object('allocated',coalesce(sum(v.amount_cents),0),'paid',coalesce(sum(v.paid),0),'payable',coalesce(sum(v.amount_cents-v.paid),0))) from visible v);
 end if;
 return result||jsonb_build_object('access',access_mode,'view',chosen_view,'is_owner',m.role_key='owner','can_manage',access_mode='manage' and chosen_view='organization');
end $$;

create function public.nucleo_finance_detail(p_org uuid,p_deal uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
declare d nucleo.commercial_deals; e nucleo.finance_entries; result jsonb; access_mode text;
begin
 access_mode:=nucleo.finance_level(p_org);
 if access_mode not in ('manage','view') then raise exception 'finance denied' using errcode='42501';end if;
 select x.* into d from nucleo.commercial_deals x where x.organization_id=p_org and x.id=p_deal and x.state='closed';
 if d.id is null then raise exception 'deal unavailable' using errcode='42501';end if;
 select x.* into e from nucleo.finance_entries x where x.organization_id=p_org and x.deal_id=d.id and x.state='approved';
 result:=jsonb_build_object('id',d.id,'revision',d.revision,'listing_title',d.listing_title,'reference_code',d.reference_code,'purpose',d.purpose,'property_origin',d.property_origin,'final_cents',d.final_cents,'closed_on',d.closed_on,
 'entry',case when e.id is null then null else jsonb_build_object('id',e.id,'rule_name',e.rule_snapshot->>'name','gross',e.gross_cents,'tax',e.tax_cents,'expense',e.expense_cents,'company',e.company_cents,'allocated',e.allocated_cents,
 'received',(select coalesce(sum(x.amount_cents),0) from nucleo.finance_movements x where x.organization_id=p_org and x.entry_id=e.id and x.kind='receipt' and x.reversed_at is null),
 'allocations',(select coalesce(jsonb_agg(to_jsonb(a) order by a.participant_role),'[]'::jsonb) from (select x.id,x.participant_role,x.amount_cents,coalesce(pr.display_name,'Membro') as member_name,
 (select coalesce(sum(y.amount_cents),0) from nucleo.finance_movements y where y.organization_id=p_org and y.entry_id=e.id and y.allocation_id=x.id and y.reversed_at is null) as paid
 from nucleo.finance_allocations x join nucleo.organization_memberships t on t.organization_id=x.organization_id and t.id=x.member_id left join nucleo.profiles pr on pr.user_id=t.user_id where x.organization_id=p_org and x.entry_id=e.id) a),
 'movements',(select coalesce(jsonb_agg(to_jsonb(x) order by x.occurred_on desc,x.id),'[]'::jsonb) from (select y.id,y.kind,y.amount_cents,y.occurred_on,y.note,y.reversed_at,y.reversal_reason,y.allocation_id from nucleo.finance_movements y where y.organization_id=p_org and y.entry_id=e.id order by y.occurred_on desc,y.id) x)) end,
 'voided',(select coalesce(jsonb_agg(to_jsonb(x) order by x.voided_at desc),'[]'::jsonb) from (select y.id,y.gross_cents,y.void_reason,y.voided_at from nucleo.finance_entries y where y.organization_id=p_org and y.deal_id=d.id and y.state='voided') x));
 if e.id is null and access_mode='manage' then
  result:=result||jsonb_build_object('rules',(select coalesce(jsonb_agg(to_jsonb(x) order by x.created_at desc,x.id),'[]'::jsonb) from (select r.id,r.name,r.purpose,r.property_origin,r.gross_rate_bps,r.tax_bps,r.expense_bps,r.seller_bps,r.captor_bps,r.referrer_bps,r.manager_bps,r.director_bps,r.active,r.created_at from nucleo.finance_rules r where r.organization_id=p_org and r.active and r.purpose=d.purpose and r.property_origin=d.property_origin) x),
   'members',(select coalesce(jsonb_agg(to_jsonb(x) order by x.name,x.id),'[]'::jsonb) from (select t.id,coalesce(pr.display_name,'Membro') as name,t.role_key from nucleo.organization_memberships t left join nucleo.profiles pr on pr.user_id=t.user_id where t.organization_id=p_org and t.state='active' and t.role_key in ('owner','administrator','manager','agent')) x));
 end if;
 return result;
end $$;

revoke all on function nucleo.finance_level(uuid),nucleo.finance_lock_manage(uuid),nucleo.finance_rate(bigint,int),nucleo.finance_calculate(bigint,nucleo.finance_rules),nucleo.finance_protect_deal(),nucleo.finance_revoke_on_membership_change() from public,anon,authenticated;
revoke all on function public.nucleo_finance_access_set(uuid,uuid,text),public.nucleo_finance_rule_create(uuid,text,text,text,int,int,int,int,int,int,int,int),public.nucleo_finance_rule_archive(uuid,uuid),public.nucleo_finance_approve(uuid,uuid,bigint,uuid,bigint,jsonb),public.nucleo_finance_movement(uuid,uuid,uuid,text,uuid,bigint,date,text),public.nucleo_finance_reverse(uuid,uuid,text),public.nucleo_finance_void(uuid,uuid,text),public.nucleo_finance_snapshot(uuid,text,text,int,date,text),public.nucleo_finance_detail(uuid,uuid) from public,anon,authenticated;
grant execute on function public.nucleo_finance_access_set(uuid,uuid,text),public.nucleo_finance_rule_create(uuid,text,text,text,int,int,int,int,int,int,int,int),public.nucleo_finance_rule_archive(uuid,uuid),public.nucleo_finance_approve(uuid,uuid,bigint,uuid,bigint,jsonb),public.nucleo_finance_movement(uuid,uuid,uuid,text,uuid,bigint,date,text),public.nucleo_finance_reverse(uuid,uuid,text),public.nucleo_finance_void(uuid,uuid,text),public.nucleo_finance_snapshot(uuid,text,text,int,date,text),public.nucleo_finance_detail(uuid,uuid) to authenticated;
commit;
