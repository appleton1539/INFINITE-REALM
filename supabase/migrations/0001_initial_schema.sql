-- INFINITE REALM database foundation
-- Supabase / PostgreSQL. Apply via Supabase SQL Editor or Supabase CLI.
create extension if not exists pgcrypto;
create extension if not exists vector with schema extensions;
grant usage on schema extensions to anon, authenticated, service_role;

-- Internal authorization helpers are kept outside the exposed public schema.
create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to anon, authenticated;

create type public.ir_role as enum ('admin','gm','player');
create type public.ir_status as enum ('draft','review','published','archived');
create type public.ir_category as enum (
  'rules','characters','spells','skills','equipment','scripts',
  'worlds','factions','items','npcs','changelogs','other'
);

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  role public.ir_role not null default 'player',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Automatically provision a player profile at signup; privilege is never user-selectable.
create or replace function private.ir_handle_new_user()
returns trigger language plpgsql security definer
set search_path = ''
as $ir_trigger$
begin
  insert into public.profiles(id, display_name, role)
  values (new.id, coalesce(new.raw_user_meta_data->>'display_name',''), 'player');
  return new;
end;
$ir_trigger$;
revoke all on function private.ir_handle_new_user() from public, anon, authenticated;
create trigger ir_on_auth_user_created
after insert on auth.users
for each row execute procedure private.ir_handle_new_user();

-- Authorization helper used by row-level security policies.
create or replace function private.ir_is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $ir_admin$
  select exists (
    select 1
    from public.profiles p
    where p.id = (select auth.uid())
      and p.role = 'admin'
  );
$ir_admin$;

create or replace function private.ir_is_gm_or_admin()
returns boolean language sql stable security definer
set search_path = ''
as $ir_gm_admin$ select exists (
  select 1 from public.profiles p where p.id = auth.uid() and p.role in ('admin','gm')
); $ir_gm_admin$;

revoke all on function private.ir_is_admin() from public;
revoke all on function private.ir_is_gm_or_admin() from public;
grant execute on function private.ir_is_admin() to anon, authenticated;
grant execute on function private.ir_is_gm_or_admin() to authenticated;

create table public.entries (
  id uuid primary key default gen_random_uuid(),
  category public.ir_category not null,
  slug text not null unique,
  title text not null,
  summary text,
  tags text[] not null default '{}',
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Versions are append-only: corrections create a new version, never overwrite history.
create table public.entry_versions (
  id uuid primary key default gen_random_uuid(),
  entry_id uuid not null references public.entries(id) on delete cascade,
  version_label text not null,
  status public.ir_status not null default 'draft',
  content_md text not null default '',
  structured_data jsonb not null default '{}'::jsonb,
  source_note text,
  change_summary text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  reviewed_by uuid references auth.users(id),
  reviewed_at timestamptz,
  published_by uuid references auth.users(id),
  published_at timestamptz,
  unique(entry_id, version_label)
);
create index entry_versions_entry_status_idx on public.entry_versions(entry_id,status);
create index entry_versions_created_by_idx on public.entry_versions(created_by);
create index entry_versions_reviewed_by_idx on public.entry_versions(reviewed_by);
create index entry_versions_published_by_idx on public.entry_versions(published_by);
create index entries_category_idx on public.entries(category);
create index entries_created_by_idx on public.entries(created_by);

-- Ownership helper used by the version-submission RLS policy.
-- SECURITY DEFINER is limited to this private helper; row_security is disabled
-- only so the function can test ownership without recursive RLS evaluation.
create or replace function private.ir_user_owns_entry(p_entry_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
set row_security = 'off'
as $ir_owns$
  select exists (
    select 1
    from public.entries e
    where e.id = p_entry_id
      and e.created_by = (select auth.uid())
  );
$ir_owns$;
revoke all on function private.ir_user_owns_entry(uuid) from public;
grant execute on function private.ir_user_owns_entry(uuid) to authenticated;

create table public.import_jobs (
  id uuid primary key default gen_random_uuid(),
  filename text not null,
  storage_path text,
  mime_type text,
  status text not null default 'queued'
    check (status in ('queued','processing','completed','failed','needs_review')),
  records_total integer not null default 0,
  records_imported integer not null default 0,
  error_report jsonb not null default '[]'::jsonb,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  completed_at timestamptz
);

create table public.knowledge_chunks (
  id uuid primary key default gen_random_uuid(),
  version_id uuid not null references public.entry_versions(id) on delete cascade,
  chunk_index integer not null,
  content text not null,
  token_count integer,
  embedding extensions.vector(1536),
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  unique(version_id,chunk_index)
);
create index knowledge_chunks_version_idx on public.knowledge_chunks(version_id);
create index knowledge_chunks_embedding_idx on public.knowledge_chunks
  using hnsw (embedding extensions.vector_cosine_ops);

create index import_jobs_created_by_idx on public.import_jobs(created_by);

create table public.audit_logs (
  id bigint generated always as identity primary key,
  actor_id uuid references auth.users(id),
  action text not null,
  table_name text not null,
  record_id uuid,
  before_data jsonb,
  after_data jsonb,
  created_at timestamptz not null default now()
);

create index audit_logs_actor_id_idx on public.audit_logs(actor_id);

-- Atomic submission RPC: create the entry and its first review version together.
create or replace function public.submit_entry_with_version(
  p_category public.ir_category,
  p_slug text,
  p_title text,
  p_summary text,
  p_tags text[],
  p_version_label text,
  p_content_md text,
  p_structured_data jsonb,
  p_change_summary text
)
returns uuid
language plpgsql
set search_path = public, pg_temp
as $ir_submit$
declare
  v_entry_id uuid;
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;
  if nullif(trim(p_title), '') is null then
    raise exception 'Title is required';
  end if;
  if nullif(trim(p_slug), '') is null then
    raise exception 'Slug is required';
  end if;

  insert into public.entries (category, slug, title, summary, tags, created_by)
  values (p_category, p_slug, trim(p_title), coalesce(p_summary, ''),
          coalesce(p_tags, array[]::text[]), v_user_id)
  returning id into v_entry_id;

  insert into public.entry_versions
    (entry_id, version_label, status, content_md, structured_data, created_by, change_summary)
  values
    (v_entry_id, coalesce(nullif(trim(p_version_label), ''), 'v1'),
     'review'::public.ir_status, coalesce(p_content_md, ''),
     coalesce(p_structured_data, '{}'::jsonb), v_user_id,
     coalesce(p_change_summary, '網站投稿'));

  return v_entry_id;
end;
$ir_submit$;
revoke all on function public.submit_entry_with_version(
  public.ir_category, text, text, text, text[], text, text, jsonb, text
) from public, anon;
grant execute on function public.submit_entry_with_version(
  public.ir_category, text, text, text, text[], text, text, jsonb, text
) to authenticated;

alter table public.profiles enable row level security;
alter table public.entries enable row level security;
alter table public.entry_versions enable row level security;
alter table public.import_jobs enable row level security;
alter table public.knowledge_chunks enable row level security;
alter table public.audit_logs enable row level security;

create policy "profiles readable by signed-in users" on public.profiles
for select to authenticated using (true);
-- Profile role and profile writes are admin-controlled; users cannot promote themselves.
create policy "admins insert profiles" on public.profiles
for insert to authenticated with check ((select private.ir_is_admin()));
create policy "admins update profiles" on public.profiles
for update to authenticated using ((select private.ir_is_admin()))
with check ((select private.ir_is_admin()));
create policy "admins delete profiles" on public.profiles
for delete to authenticated using ((select private.ir_is_admin()));

create policy "published entries public, drafts owner or admin" on public.entries
for select to anon, authenticated using (
  exists (
    select 1 from public.entry_versions v
    where v.entry_id = public.entries.id and v.status = 'published'
  )
  or created_by = (select auth.uid())
  or (select private.ir_is_admin())
);
create policy "signed-in users submit entries" on public.entries
for insert to authenticated with check (created_by = (select auth.uid()));
create policy "admins update entries" on public.entries
for update to authenticated using ((select private.ir_is_admin())) with check ((select private.ir_is_admin()));
create policy "admins delete entries" on public.entries
for delete to authenticated using ((select private.ir_is_admin()));

create policy "published versions public, drafts owner or admin" on public.entry_versions
for select to anon, authenticated using (
  status = 'published' or created_by = (select auth.uid()) or (select private.ir_is_admin())
);
create policy "users create own draft or review submission" on public.entry_versions
for insert to authenticated with check (
  created_by = (select auth.uid())
  and status in ('draft','review')
  and (select private.ir_user_owns_entry(entry_id))
);
create policy "admins update versions" on public.entry_versions
for update to authenticated using ((select private.ir_is_admin())) with check ((select private.ir_is_admin()));
create policy "admins delete versions" on public.entry_versions
for delete to authenticated using ((select private.ir_is_admin()));

create policy "owners and admins view import jobs" on public.import_jobs
for select to authenticated using (created_by = (select auth.uid()) or (select private.ir_is_admin()));
create policy "users create import jobs" on public.import_jobs
for insert to authenticated with check (created_by = (select auth.uid()));
create policy "admins update import jobs" on public.import_jobs
for update to authenticated using ((select private.ir_is_admin()))
with check ((select private.ir_is_admin()));
create policy "admins delete import jobs" on public.import_jobs
for delete to authenticated using ((select private.ir_is_admin()));

create policy "published chunks searchable" on public.knowledge_chunks
for select to anon, authenticated using (
  exists (select 1 from public.entry_versions v
    where v.id = version_id and v.status = 'published')
  or (select private.ir_is_admin())
);
create policy "admins insert chunks" on public.knowledge_chunks
for insert to authenticated with check ((select private.ir_is_admin()));
create policy "admins update chunks" on public.knowledge_chunks
for update to authenticated using ((select private.ir_is_admin()))
with check ((select private.ir_is_admin()));
create policy "admins delete chunks" on public.knowledge_chunks
for delete to authenticated using ((select private.ir_is_admin()));

create policy "admins read audit logs" on public.audit_logs
for select to authenticated using (private.ir_is_admin());
create policy "admins insert audit logs" on public.audit_logs
for insert to authenticated with check ((select private.ir_is_admin()));

-- Explicit least-privilege Data API grants; RLS remains the row-level security boundary.
revoke all privileges on all tables in schema public from public;
revoke all privileges on all tables in schema public from anon;
revoke all privileges on all tables in schema public from authenticated;

grant select on public.profiles to authenticated;
grant insert, update, delete on public.profiles to authenticated;
grant select on public.entries to anon, authenticated;
grant insert, update, delete on public.entries to authenticated;
grant select on public.entry_versions to anon, authenticated;
grant insert, update, delete on public.entry_versions to authenticated;
grant select, insert, update, delete on public.import_jobs to authenticated;
grant select, insert, update, delete on public.knowledge_chunks to authenticated;
grant select on public.knowledge_chunks to anon;
grant select, insert on public.audit_logs to authenticated;

create view public.published_knowledge
with (security_invoker = true) as
select e.id as entry_id, e.category, e.slug, e.title, e.summary, e.tags,
       v.id as version_id, v.version_label, v.content_md, v.structured_data,
       v.source_note, v.published_at
from public.entries e
join lateral (
  select ev.* from public.entry_versions ev
  where ev.entry_id = e.id and ev.status = 'published'
  order by ev.published_at desc nulls last, ev.created_at desc
  limit 1
) v on true;

-- After the first admin account signs up, promote it manually:
-- update public.profiles set role='admin' where id='AUTH_USER_UUID';
grant select on public.published_knowledge to anon, authenticated;
-- Never expose the Supabase service_role key in browser code.

-- Private character image storage. Files are isolated by authenticated user ID.
insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values ('character-images','character-images',false,5242880,
  array['image/jpeg','image/png','image/webp','image/gif'])
on conflict (id) do update set
  public=false,
  file_size_limit=5242880,
  allowed_mime_types=array['image/jpeg','image/png','image/webp','image/gif'];

create policy "users upload own character images" on storage.objects
for insert to authenticated
with check (
  bucket_id = 'character-images'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

create policy "owners and admins read character images" on storage.objects
for select to authenticated
using (
  bucket_id = 'character-images'
  and (
    (storage.foldername(name))[1] = (select auth.uid())::text
    or (select private.ir_is_admin())
  )
);

create policy "public read published character images" on storage.objects
for select to anon, authenticated
using (
  bucket_id = 'character-images'
  and exists (
    select 1 from public.entry_versions v
    join public.entries e on e.id = v.entry_id
    where v.status = 'published'
      and e.category = 'characters'
      and v.structured_data->'portrait'->>'path' = storage.objects.name
  )
);

create policy "owners and admins delete character images" on storage.objects
for delete to authenticated
using (
  bucket_id = 'character-images'
  and (
    (storage.foldername(name))[1] = (select auth.uid())::text
    or (select private.ir_is_admin())
  )
);
