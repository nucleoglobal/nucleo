begin;
create or replace function nucleo.site_valid(p_config jsonb)
returns boolean language sql immutable set search_path=pg_catalog
as $$
 select coalesce(jsonb_typeof(p_config)='object' and p_config ?& array['slug','model','brand','title','subtitle','accent'] and
  (p_config-array['slug','model','brand','title','subtitle','accent','header'])='{}'::jsonb and
  (not (p_config ? 'header') or (jsonb_typeof(p_config->'header')='string' and p_config->>'header' in ('theme','light','dark'))) and
  jsonb_typeof(p_config->'slug')='string' and p_config->>'slug' ~ '^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$' and p_config->>'slug' not like '%--%' and
  p_config->>'slug' not in ('admin','api','painel','nucleo','www','control','login','preview') and
  jsonb_typeof(p_config->'model')='string' and p_config->>'model' in ('signature','essence','urban','elevate','living') and
  jsonb_typeof(p_config->'brand')='string' and char_length(btrim(p_config->>'brand')) between 2 and 80 and
  jsonb_typeof(p_config->'title')='string' and char_length(btrim(p_config->>'title')) between 3 and 120 and
  jsonb_typeof(p_config->'subtitle')='string' and char_length(btrim(p_config->>'subtitle')) between 3 and 240 and
  jsonb_typeof(p_config->'accent')='string' and (p_config->>'accent'='' or p_config->>'accent' ~ '^#[0-9a-fA-F]{6}$') and
  not (((p_config->>'brand') || (p_config->>'title') || (p_config->>'subtitle')) ~ '[[:cntrl:]]'),false);
 $$;
commit;
