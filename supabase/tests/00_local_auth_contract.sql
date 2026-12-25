-- ONLY FOR THE DISPOSABLE VANILLA POSTGRES TEST CONTAINER.
-- This is a minimal Supabase auth contract shim for RLS tests, NOT real auth.
-- Never apply this file to a real Supabase project.
create role anon nologin;
create role authenticated nologin;
create role service_role nologin;
create schema auth;
create table auth.users (id uuid primary key, email text);
create function auth.uid() returns uuid language sql stable
as $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
grant usage on schema auth to authenticated;
grant execute on function auth.uid() to authenticated;
alter table auth.users add column email_confirmed_at timestamptz;
create schema storage;
create table storage.buckets(id text primary key,name text not null,public boolean not null default false,file_size_limit bigint,allowed_mime_types text[]);
create table storage.objects(id uuid primary key default gen_random_uuid(),bucket_id text not null references storage.buckets(id),name text not null,unique(bucket_id,name));
alter table storage.objects enable row level security;
grant usage on schema storage to authenticated,anon;
grant select,insert,delete on storage.objects to authenticated,anon;
-- Test-only JWT assurance claim. Real assurance is signed by Supabase Auth.
create function auth.jwt() returns jsonb language sql stable as $$
 select jsonb_build_object('aal',coalesce(nullif(current_setting('request.jwt.claim.aal',true),''),'aal1'));
$$;
grant execute on function auth.jwt() to authenticated;
