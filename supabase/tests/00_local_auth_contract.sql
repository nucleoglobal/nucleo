-- ONLY FOR THE DISPOSABLE VANILLA POSTGRES TEST CONTAINER.
-- This is a minimal Supabase auth contract shim for RLS tests, NOT real auth.
-- Never apply this file to a real Supabase project.
create role anon nologin;
create role authenticated nologin;
create schema auth;
create table auth.users (id uuid primary key, email text);
create function auth.uid() returns uuid language sql stable
as $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
grant usage on schema auth to authenticated;
grant execute on function auth.uid() to authenticated;
