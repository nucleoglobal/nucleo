begin;
-- Replaces only the check; all original labels remain valid.
alter table nucleo.listing_details
 drop constraint listing_condo_amenities_allowed,
 add column condo_other text not null default '',
 add constraint listing_condo_amenities_allowed check(
  array_position(condo_amenities,null) is null and cardinality(condo_amenities)<=134
  and condo_amenities <@ array['piscina','piscina aquecida','piscina coberta','piscina infantil','piscina com raia','piscina de borda infinita','piscina externa','solário','deck molhado','spa','sauna','sauna seca','sauna úmida','hidromassagem','ofurô','sala de massagem','espaço de relaxamento','sala de beleza','sala de pilates','sala de yoga','academia','academia ao ar livre','quadra esportiva','quadra de tênis','quadra de beach tennis','quadra de padel','quadra de squash','quadra de areia','campo de futebol','pista de caminhada','pista de corrida','pista de skate','mini golfe','simulador de golfe','estúdio funcional','parede de escalada','pista de cooper','ciclovia','salão de festas','salão de festas infantil','salão de festas gourmet','espaço gourmet','churrasqueira coletiva','forno de pizza','wine bar','adega climatizada coletiva','pub','lounge','rooftop','terraço panorâmico','cinema','sala de jogos','sala de jogos eletrônicos','espaço teen','playground','brinquedoteca','playground coberto','biblioteca','sala de música','sala de estudos','espaço de convivência','espaço de eventos','espaço de piquenique','fire pit','praça interna','jardim','jardim sensorial','bosque privativo','área verde','horta comunitária','pomar','lago ornamental','trilha ecológica','pet place','pet care','pet wash','parque para pets','espaço zen','redário','portaria 24 horas','portaria remota','controle de acesso','monitoramento por câmeras','segurança 24 horas','eclusa de segurança','reconhecimento facial','acesso biométrico','guarita','cerca elétrica','alarme perimetral','portão eletrônico','controle de visitantes','vaga para embarque e desembarque','mercado interno','marketplace / minimercado','coworking','sala de reunião','espaço delivery','entregas e encomendas','locker inteligente','lavanderia coletiva','lavanderia self-service','concierge','serviço de recepção','serviço de manobrista','serviço de limpeza','serviço de manutenção','loja de conveniência','café','restaurante','espaço para funcionários','elevador','elevador de serviço','elevador panorâmico','bicicletário','oficina de bicicletas','estacionamento para visitantes','vaga para motos','carregador para veículos elétricos','acessibilidade','gerador','energia solar','captação de água da chuva','reuso de água','coleta seletiva','compostagem','infraestrutura para internet','wi-fi nas áreas comuns','aquecimento central','depósito coletivo','lavador de veículos','hall social','entrada de serviço','escada pressurizada']::text[]
  and (coalesce(condo_status,'unknown')='yes' or cardinality(condo_amenities)=0)),
 add constraint listing_condo_other_public check(
  char_length(condo_other)<=2000 and (coalesce(condo_status,'unknown')='yes' or condo_other='')
  and condo_other !~* '(<|>|@|https?://|www[.]|([0-9][ .()/-]*){8})'
  and regexp_replace(condo_other,E'[\n\r\t]','','g') !~ '[[:cntrl:]]');

create or replace function public.nucleo_save_listing_intake(p_listing uuid,p_revision bigint,p_details jsonb)
returns bigint language plpgsql security definer set search_path=pg_catalog,nucleo
as $$
declare d nucleo.listing_details%rowtype; current_revision bigint; previous_condo_status text; previous_condo_amenities text[]; previous_building_name text; previous_condo_other text;
begin
 if not nucleo.can_edit_draft_content(p_listing) then raise exception 'draft unavailable' using errcode='42501';end if;
 perform 1 from nucleo.listings where id=p_listing for update;
 if not nucleo.can_edit_draft_content(p_listing) then raise exception 'draft unavailable' using errcode='42501';end if;
 select revision,condo_status,condo_amenities,building_name,condo_other into current_revision,previous_condo_status,previous_condo_amenities,previous_building_name,previous_condo_other from nucleo.listing_details where listing_id=p_listing;
 if p_revision is distinct from coalesce(current_revision,0) then raise exception 'stale intake' using errcode='22023';end if;
 if p_details is null or jsonb_typeof(p_details)<>'object' or octet_length(p_details::text)>50000 then raise exception 'invalid intake' using errcode='22023';end if;
 d:=jsonb_populate_record(null::nucleo.listing_details,p_details);
 -- Compatibility for older clients; an omitted condominium payload does not wipe amenities.
 if not (p_details ? 'condo_status') then
  d.condo_status:=previous_condo_status; d.condo_amenities:=previous_condo_amenities;
  if not (p_details ? 'building_name') then d.building_name:=previous_building_name;end if;
 end if;
 if not (p_details ? 'condo_other') and d.condo_status='yes' then d.condo_other:=previous_condo_other;end if;
 if d.condo_status='yes' and nullif(btrim(d.building_name),'') is null then raise exception 'condominium name required' using errcode='22023';end if;
 insert into nucleo.listing_details(listing_id,revision,street,street_number,complement,neighborhood,city,uf,postal_code,area_m2,bedrooms,suites,bathrooms,parking,condo_cents,iptu_annual_cents,description,features,total_area_m2,building_name,floor,furnishing,condition,occupancy,condo_status,condo_amenities,condo_other)
 values(p_listing,coalesce(current_revision,0)+1,btrim(d.street),btrim(d.street_number),coalesce(btrim(d.complement),''),btrim(d.neighborhood),btrim(d.city),upper(btrim(d.uf)),d.postal_code,d.area_m2,d.bedrooms,d.suites,d.bathrooms,d.parking,d.condo_cents,d.iptu_annual_cents,coalesce(d.description,''),coalesce(d.features,''),d.total_area_m2,d.building_name,d.floor,d.furnishing,d.condition,d.occupancy,d.condo_status,coalesce(d.condo_amenities,'{}'::text[]),coalesce(btrim(d.condo_other),''))
 on conflict(listing_id) do update set revision=excluded.revision,street=excluded.street,street_number=excluded.street_number,complement=excluded.complement,neighborhood=excluded.neighborhood,city=excluded.city,uf=excluded.uf,postal_code=excluded.postal_code,area_m2=excluded.area_m2,bedrooms=excluded.bedrooms,suites=excluded.suites,bathrooms=excluded.bathrooms,parking=excluded.parking,condo_cents=excluded.condo_cents,iptu_annual_cents=excluded.iptu_annual_cents,description=excluded.description,features=excluded.features,total_area_m2=excluded.total_area_m2,building_name=excluded.building_name,floor=excluded.floor,furnishing=excluded.furnishing,condition=excluded.condition,occupancy=excluded.occupancy,condo_status=excluded.condo_status,condo_amenities=excluded.condo_amenities,condo_other=excluded.condo_other,updated_at=now();
 return coalesce(current_revision,0)+1;
end $$;

create or replace view nucleo.public_eligible_offers as
 select distinct on (g.group_id,l.purpose,o.id)
 g.group_id,l.purpose,p.category,d.neighborhood,d.city,d.uf,d.bedrooms,d.parking,d.area_m2,
 l.price_cents,o.id as advertiser_id,o.public_name as advertiser_name,r.created_at as released_at, l.id as listing_id,l.title,d.description,d.features,d.suites,d.bathrooms,d.total_area_m2,d.condo_cents,d.iptu_annual_cents,d.furnishing,d.condition,d.occupancy,d.condo_amenities,d.condo_other
 from nucleo.public_listing_group_links g
 join nucleo.release_requests r on r.id=g.release_id and r.listing_id=g.listing_id
 join nucleo.listings l on l.id=g.listing_id
 join nucleo.canonical_properties p on p.id=l.property_id
 join nucleo.listing_details d on d.listing_id=l.id
 join nucleo.organizations o on o.id=l.organization_id
 where r.state='ready' and nucleo.release_is_current(r) and not exists(select 1 from nucleo.listing_moderation_blocks b where b.listing_id=l.id)
 order by g.group_id,l.purpose,o.id,r.created_at desc,r.id;
revoke all on nucleo.public_eligible_offers from public,anon,authenticated;


create or replace function public.nucleo_public_property(p_group uuid,p_purpose text)
returns jsonb language sql stable security definer set search_path=pg_catalog,nucleo
as $$
 with offers as (select * from nucleo.public_eligible_offers where group_id=p_group and purpose=p_purpose),
 grouped as (
 select group_id as id,purpose,category,min(neighborhood) as neighborhood,min(city) as city,min(uf) as uf,
 case when min(bedrooms)=max(bedrooms) then min(bedrooms) else null end as bedrooms,
 case when min(parking)=max(parking) then min(parking) else null end as parking,
 case when min(area_m2)=max(area_m2) then min(area_m2) else null end as area,
 min(price_cents) as price_cents,count(*) as advertiser_count,max(released_at) as released_at
 from offers group by group_id,purpose,category
 )
 select to_jsonb(grouped)||jsonb_build_object(
 'cover_photo',nucleo.public_cover_photo(grouped.id,grouped.purpose),
 'offers',(select jsonb_agg(jsonb_build_object('id',advertiser_id,'name',advertiser_name,'price_cents',price_cents,
 'title',title,'description',description,'features',features,'condo_amenities',condo_amenities,'condo_other',condo_other,'bedrooms',bedrooms,'parking',parking,'area',area_m2,'suites',suites,'bathrooms',bathrooms,'total_area_m2',total_area_m2,
 'condo_cents',condo_cents,'iptu_annual_cents',iptu_annual_cents,'furnishing',furnishing,'condition',condition,'occupancy',occupancy,
 'photos',(select coalesce(jsonb_agg(a.photo_id order by a.slot,a.photo_id),'[]'::jsonb) from nucleo.public_photo_assets a where a.listing_id=offers.listing_id))
 order by advertiser_name,advertiser_id) from offers)) from grouped;
$$;

create or replace function public.nucleo_shared_listing_detail(p_listing uuid)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$
begin
 if not exists(select 1 from nucleo.listings l where l.id=p_listing and nucleo.is_active_member(l.organization_id)) then
  raise exception 'listing unavailable' using errcode='42501';end if;
 return (select jsonb_build_object(
 'id',l.id,'organization_id',l.organization_id,'reference_code',l.reference_code,'title',e.title,
 'purpose',e.purpose,'category',e.category,'price_cents',e.price_cents,'availability',l.availability,
 'group_id',e.group_id,'neighborhood',e.neighborhood,'city',e.city,'uf',e.uf,
 'assigned_name',coalesce(pr.display_name,'Membro sem perfil'),'description',e.description,'features',e.features,'condo_amenities',e.condo_amenities,'condo_other',e.condo_other,
 'bedrooms',e.bedrooms,'bathrooms',e.bathrooms,'suites',e.suites,'parking',e.parking,'area_m2',e.area_m2,
 'total_area_m2',e.total_area_m2,'condo_cents',e.condo_cents,'iptu_annual_cents',e.iptu_annual_cents,
 'furnishing',e.furnishing,'condition',e.condition,'occupancy',e.occupancy,
 'photos',(select coalesce(jsonb_agg(a.photo_id order by a.photo_rank,a.photo_id),'[]'::jsonb) from nucleo.public_photo_assets a where a.listing_id=l.id))
 from nucleo.public_eligible_offers e join nucleo.listings l on l.id=e.listing_id
 join nucleo.organization_memberships m on m.id=l.assigned_membership_id
 left join nucleo.profiles pr on pr.user_id=m.user_id where l.id=p_listing);
end $$;
create or replace function nucleo.search_catalog_scoped(p_org uuid,p_purpose text,p_categories text[],p_locations text[],p_beds integer,p_parking integer,p_suites integer,p_area integer,p_price bigint,p_amenities text[],p_empty boolean,p_page integer)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$ begin
 if p_purpose not in ('sale','rent','all') or cardinality(p_categories)>7 or cardinality(p_locations)>10 or cardinality(p_amenities)>11
 or p_page is null or p_page not between 1 and 416667 or p_beds not between 0 and 100 or p_parking not between 0 and 100 or p_suites not between 0 and 100
 or p_area not between 1 and 1000000 or p_price not between 1 and 9007199254740991
 or exists(select 1 from unnest(p_locations) as loc(value) where char_length(loc.value)>100 or char_length(btrim(loc.value))<1) then raise exception 'invalid search' using errcode='22023';end if;
 return (with matched as (
 select e.*,array(select distinct amenity from unnest(nucleo.search_amenities(coalesce(e.description,'')||' '||coalesce(e.features,''),p_amenities)||nucleo.search_amenities(array_to_string(e.condo_amenities,', '),p_amenities)||nucleo.search_amenities(e.condo_other,p_amenities)) as listed(amenity) order by amenity) as mentions
 from nucleo.public_eligible_offers e
 where not coalesce(p_empty,false) and (p_org is null or e.advertiser_id=p_org)
 and (p_purpose is null or p_purpose='all' or e.purpose=p_purpose)
 and (coalesce(cardinality(p_categories),0)=0 or e.category=any(p_categories))
 and (coalesce(cardinality(p_locations),0)=0 or exists(select 1 from unnest(p_locations) as loc(value) where position(nucleo.public_fold(btrim(loc.value)) in nucleo.public_fold(coalesce(e.neighborhood,'')||', '||coalesce(e.city,'')||', '||coalesce(e.uf,'')))>0))
 and (p_beds is null or e.bedrooms>=p_beds) and (p_parking is null or e.parking>=p_parking) and (p_suites is null or e.suites>=p_suites)
 and (p_area is null or e.area_m2>=p_area) and (p_price is null or e.price_cents<=p_price)
 ), ranked as (
 select m.*,count(*) over(partition by group_id,purpose) as advertiser_count,row_number() over(partition by group_id,purpose order by cardinality(mentions) desc,price_cents,advertiser_id) as pick
 from matched m
 ), selected as (select * from ranked where pick=1), page_rows as (
 select r.group_id as id,r.purpose,r.category,r.neighborhood,r.city,r.uf,r.bedrooms,r.parking,r.area_m2 as area,r.area_m2,r.suites,
 r.price_cents,r.advertiser_count,r.advertiser_id as matched_offer_id,r.released_at,r.title,r.description,r.mentions,
 (select a.photo_id from nucleo.public_photo_assets a where a.listing_id=r.listing_id order by a.photo_rank,a.photo_id limit 1) as cover_photo
 from selected r order by cardinality(r.mentions) desc,r.released_at desc,r.group_id,r.purpose limit 24 offset (p_page-1)*24
 )
 select jsonb_build_object('total',(select count(*) from selected),'items',(select coalesce(jsonb_agg(to_jsonb(p)||jsonb_build_object('photo_id',p.cover_photo) order by cardinality(p.mentions) desc,p.released_at desc,p.id,p.purpose),'[]'::jsonb) from page_rows p)));
end $$;
create or replace function public.nucleo_compare_public(p_slug text,p_refs jsonb)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog,nucleo
as $$ declare org uuid;begin
 if jsonb_typeof(p_refs) is distinct from 'array' then raise exception 'invalid selection' using errcode='22023';end if;
 if jsonb_array_length(p_refs)>24 then raise exception 'request batch too large' using errcode='22023';end if;
 if p_slug is not null then
 select s.organization_id into org from nucleo.agency_sites s where s.published_slug=p_slug and nucleo.site_is_live(s.organization_id);
 if org is null then return '[]'::jsonb;end if;
 end if;
 return (with refs as (
 select distinct x.value->>'id' as id,x.value->>'purpose' as purpose from jsonb_array_elements(p_refs) as x(value)
 where x.value->>'id' ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' and x.value->>'purpose' in ('sale','rent')
 ), picked as (
 select distinct on(e.group_id,e.purpose) e.* from nucleo.public_eligible_offers e join refs r on r.id=e.group_id::text and r.purpose=e.purpose
 where org is null or e.advertiser_id=org
 order by e.group_id,e.purpose,e.price_cents,e.advertiser_id
 )
 select coalesce(jsonb_agg(jsonb_build_object('id',e.group_id,'purpose',e.purpose,'category',e.category,'title',e.title,'neighborhood',e.neighborhood,'city',e.city,'uf',e.uf,'price_cents',e.price_cents,'bedrooms',e.bedrooms,'parking',e.parking,'suites',e.suites,'area',e.area_m2,'condo_cents',e.condo_cents,'iptu_annual_cents',e.iptu_annual_cents,'advertiser_id',e.advertiser_id,'advertiser_name',e.advertiser_name,
 'mentions',array(select distinct amenity from unnest(nucleo.search_amenities(coalesce(e.description,'')||' '||coalesce(e.features,''),array['pool','balcony','barbecue','gym','elevator','furnished','garden','doorman','playground','office','suite'])||nucleo.search_amenities(array_to_string(e.condo_amenities,', '),array['pool','balcony','barbecue','gym','elevator','furnished','garden','doorman','playground','office','suite'])||nucleo.search_amenities(e.condo_other,array['pool','balcony','barbecue','gym','elevator','furnished','garden','doorman','playground','office','suite'])) as listed(amenity) order by amenity),
 'photo_id',(select a.photo_id from nucleo.public_photo_assets a where a.listing_id=e.listing_id order by a.photo_rank,a.photo_id limit 1)) order by e.group_id,e.purpose),'[]'::jsonb) from picked e);
end $$;
commit;
