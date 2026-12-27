begin;
do $$ declare cfg jsonb:='{"slug":"header-agency","model":"urban","brand":"Agency","title":"Find your home","subtitle":"Explore our properties","accent":""}';begin
 if not nucleo.site_valid(cfg) then raise exception 'existing config rejected';end if;
 foreach cfg in array array[cfg||'{"header":"light"}'::jsonb,cfg||'{"header":"dark"}'::jsonb,cfg||'{"header":"theme"}'::jsonb] loop
  if not nucleo.site_valid(cfg) then raise exception 'valid header rejected';end if;
 end loop;
 if nucleo.site_valid(cfg||'{"header":"red"}'::jsonb) or nucleo.site_valid(cfg||'{"header":null}'::jsonb) or nucleo.site_valid(cfg||'{"header":{"color":"white"}}'::jsonb) or nucleo.site_valid(cfg||'{"unknown":true}'::jsonb) then raise exception 'invalid config accepted';end if;
end $$;
rollback;
select 'PASS: legacy configs, explicit header themes and validation' as result;
