begin;
create function nucleo.site_institutional_valid(p_data jsonb)
returns boolean language sql immutable set search_path=pg_catalog
as $$
 select case when jsonb_typeof(p_data)='object' then coalesce(
  p_data ?& array['name','phone','whatsapp','email','street','number','complement','neighborhood','city','uf','cep','creci','cnpj','instagram','facebook','hours'] and
  (p_data-array['name','phone','whatsapp','email','street','number','complement','neighborhood','city','uf','cep','creci','cnpj','instagram','facebook','hours'])='{}'::jsonb and
  not exists(select 1 from (values ('name',120),('phone',15),('whatsapp',15),('email',254),('street',160),('number',20),('complement',80),('neighborhood',100),('city',100),('uf',2),('cep',9),('creci',40),('cnpj',18),('instagram',30),('facebook',80),('hours',120)) as limits(field,max_length)
   where jsonb_typeof(p_data->limits.field) is distinct from 'string' or char_length(p_data->>limits.field)>limits.max_length or (p_data->>limits.field) ~ '[[:cntrl:]]') and
  (p_data->>'phone'='' or p_data->>'phone' ~ '^[(][0-9]{2}[)] [0-9]{4,5}-[0-9]{4}$') and
  (p_data->>'whatsapp'='' or p_data->>'whatsapp' ~ '^[(][0-9]{2}[)] [0-9]{4,5}-[0-9]{4}$') and
  (p_data->>'email'='' or p_data->>'email' ~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$') and
  (p_data->>'cep'='' or p_data->>'cep' ~ '^[0-9]{5}-[0-9]{3}$') and
  (p_data->>'cnpj'='' or p_data->>'cnpj' ~ '^[0-9A-Z]{2}[.][0-9A-Z]{3}[.][0-9A-Z]{3}/[0-9A-Z]{4}-[0-9]{2}$') and
  p_data->>'uf' in ('','AC','AL','AP','AM','BA','CE','DF','ES','GO','MA','MT','MS','MG','PA','PB','PR','PE','PI','RJ','RN','RS','RO','RR','SC','SP','SE','TO') and
  (p_data->>'instagram'='' or p_data->>'instagram' ~ '^[A-Za-z0-9._]+$') and
  (p_data->>'facebook'='' or p_data->>'facebook' ~ '^[A-Za-z0-9._-]+$'),false) else false end;
 $$;
revoke all on function nucleo.site_institutional_valid(jsonb) from public,anon,authenticated,service_role;

create or replace function nucleo.site_valid(p_config jsonb)
returns boolean language sql immutable set search_path=pg_catalog
as $$
 select case when jsonb_typeof(p_config)='object' then coalesce( p_config ?& array['slug','model','brand','title','subtitle','accent'] and
  (p_config-array['slug','model','brand','title','subtitle','accent','header','institutional'])='{}'::jsonb and
  (not (p_config ? 'header') or (jsonb_typeof(p_config->'header')='string' and p_config->>'header' in ('theme','light','dark'))) and
  (not (p_config ? 'institutional') or nucleo.site_institutional_valid(p_config->'institutional')) and
  jsonb_typeof(p_config->'slug')='string' and p_config->>'slug' ~ '^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$' and p_config->>'slug' not like '%--%' and
  p_config->>'slug' not in ('admin','api','painel','nucleo','www','control','login','preview') and
  jsonb_typeof(p_config->'model')='string' and p_config->>'model' in ('panorama','signature','essence','urban','elevate','living') and
  jsonb_typeof(p_config->'brand')='string' and char_length(btrim(p_config->>'brand')) between 2 and 80 and
  jsonb_typeof(p_config->'title')='string' and char_length(btrim(p_config->>'title')) between 3 and 120 and
  jsonb_typeof(p_config->'subtitle')='string' and char_length(btrim(p_config->>'subtitle')) between 3 and 240 and
  jsonb_typeof(p_config->'accent')='string' and (p_config->>'accent'='' or p_config->>'accent' ~ '^#[0-9a-fA-F]{6}$') and
  not (((p_config->>'brand') || (p_config->>'title') || (p_config->>'subtitle')) ~ '[[:cntrl:]]'),false) else false end;
 $$;

commit;
