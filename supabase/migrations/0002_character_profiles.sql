-- INFINITE REALM 0002: private character records and safe public portraits
-- One character per account. Full character data is private to its owner and administrators.

create type public.ir_character_status as enum ('pending','active','returned','suspended');

create table public.characters (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null unique references auth.users(id) on delete restrict,
  source_entry_id uuid not null unique references public.entries(id) on delete restrict,
  status public.ir_character_status not null default 'pending',
  character_data jsonb not null,
  portrait_path text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  approved_at timestamptz,
  approved_by uuid references auth.users(id),
  constraint characters_data_is_object check (jsonb_typeof(character_data) = 'object')
);

create index characters_status_idx on public.characters(status);
create index characters_owner_idx on public.characters(owner_id);

alter table public.characters enable row level security;
create policy "owners and admins read own character" on public.characters
for select to authenticated
using (owner_id = (select auth.uid()) or (select private.ir_is_admin()));
create policy "admins update characters" on public.characters
for update to authenticated
using ((select private.ir_is_admin()))
with check ((select private.ir_is_admin()));

revoke all on public.characters from public, anon, authenticated;
grant select, update on public.characters to authenticated;

-- This table contains only fields explicitly allowed on public profiles.
-- It deliberately does not contain character names, attributes, skills, inventory, or biography.
create table public.character_public_profiles (
  character_id uuid primary key references public.characters(id) on delete cascade,
  portrait_path text,
  participated_instance_names text[] not null default '{}',
  participation_count integer not null default 0 check (participation_count >= 0)
);

alter table public.character_public_profiles enable row level security;
create policy "public may read safe character profile fields" on public.character_public_profiles
for select to anon, authenticated using (true);
create policy "admins manage public character profile fields" on public.character_public_profiles
for all to authenticated
using ((select private.ir_is_admin()))
with check ((select private.ir_is_admin()));

revoke all on public.character_public_profiles from public, anon, authenticated;
grant select on public.character_public_profiles to anon, authenticated;
grant insert, update, delete on public.character_public_profiles to authenticated;

-- Backfill one canonical character per account. Prefer a published record over a pending one,
-- then choose the newest eligible version. Older draft submissions remain in the audit/submission history.
with candidates as (
  select distinct on (e.created_by)
    e.created_by as owner_id,
    e.id as source_entry_id,
    v.structured_data as character_data,
    v.structured_data #>> '{portrait,path}' as portrait_path,
    v.status
  from public.entries e
  join public.entry_versions v on v.entry_id = e.id
  where e.category = 'characters'
    and e.created_by is not null
    and v.status in ('published','review')
  order by e.created_by,
    case v.status when 'published' then 0 else 1 end,
    coalesce(v.published_at, v.created_at) desc,
    v.created_at desc
)
insert into public.characters
  (owner_id, source_entry_id, status, character_data, portrait_path, approved_at, approved_by)
select owner_id, source_entry_id,
       case when status = 'published' then 'active'::public.ir_character_status
            else 'pending'::public.ir_character_status end,
       coalesce(character_data, '{}'::jsonb), portrait_path,
       case when status = 'published' then now() else null end,
       null
from candidates
on conflict (owner_id) do nothing;

insert into public.character_public_profiles
  (character_id, portrait_path)
select id, portrait_path
from public.characters
where status = 'active'
on conflict (character_id) do update
set portrait_path = excluded.portrait_path;

-- Only the authenticated owner may submit; the unique owner_id constraint prevents alternate slots.
create or replace function private.ir_submit_character_with_version(
  p_title text,
  p_summary text,
  p_content_md text,
  p_character_data jsonb,
  p_portrait_path text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $ir_submit_character$
declare
  v_user_id uuid := auth.uid();
  v_entry_id uuid;
  v_character_id uuid;
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;
  if nullif(trim(p_title), '') is null then
    raise exception 'Character name is required';
  end if;
  if p_portrait_path is null
     or left(p_portrait_path, length(v_user_id::text) + 1) <> v_user_id::text || '/' then
    raise exception 'A portrait uploaded to your own character folder is required';
  end if;
  if p_character_data is null or jsonb_typeof(p_character_data) <> 'object' then
    raise exception 'Character data must be a JSON object';
  end if;
  if exists (select 1 from public.characters c where c.owner_id = v_user_id) then
    raise exception 'This account already has a character. A second character slot is not allowed.';
  end if;

  insert into public.entries(category, slug, title, summary, tags, created_by)
  values ('characters'::public.ir_category, 'character-' || gen_random_uuid()::text,
          trim(p_title), coalesce(p_summary, ''), array['characters']::text[], v_user_id)
  returning id into v_entry_id;

  insert into public.entry_versions
    (entry_id, version_label, status, content_md, structured_data, created_by, change_summary)
  values (v_entry_id, 'v1', 'review'::public.ir_status,
          coalesce(p_content_md, ''), p_character_data, v_user_id, '角色首次投稿');

  insert into public.characters(owner_id, source_entry_id, status, character_data, portrait_path)
  values (v_user_id, v_entry_id, 'pending'::public.ir_character_status,
          p_character_data, p_portrait_path)
  returning id into v_character_id;

  return v_character_id;
end;
$ir_submit_character$;

revoke all on function private.ir_submit_character_with_version(text,text,text,jsonb,text) from public, anon;
grant execute on function private.ir_submit_character_with_version(text,text,text,jsonb,text) to authenticated;

-- Keep the canonical character status synchronized with the review workflow.
create or replace function private.ir_sync_character_review_status()
returns trigger
language plpgsql
security definer
set search_path = ''
as $ir_sync_review$
begin
  if new.status = 'published' then
    update public.characters c
    set status = 'active',
        approved_at = coalesce(new.published_at, now()),
        approved_by = new.published_by,
        updated_at = now()
    from public.entries e
    where c.source_entry_id = e.id
      and e.id = new.entry_id
      and e.category = 'characters';
  elsif new.status = 'draft' and old.status = 'review' then
    update public.characters c
    set status = 'returned', updated_at = now()
    from public.entries e
    where c.source_entry_id = e.id
      and e.id = new.entry_id
      and e.category = 'characters';
  end if;
  return new;
end;
$ir_sync_review$;

revoke all on function private.ir_sync_character_review_status() from public, anon, authenticated;
create trigger ir_character_review_status_sync
after update of status on public.entry_versions
for each row
when (old.status is distinct from new.status)
execute function private.ir_sync_character_review_status();

-- Publish only the portrait and the two public-history fields when a character is approved.
create or replace function private.ir_sync_character_public_profile()
returns trigger
language plpgsql
security definer
set search_path = ''
as $ir_sync_profile$
begin
  if new.status = 'active' then
    insert into public.character_public_profiles(character_id, portrait_path)
    values (new.id, new.portrait_path)
    on conflict (character_id) do update
      set portrait_path = excluded.portrait_path;
  else
    delete from public.character_public_profiles where character_id = new.id;
  end if;
  return new;
end;
$ir_sync_profile$;

revoke all on function private.ir_sync_character_public_profile() from public, anon, authenticated;
create trigger ir_character_public_profile_sync
after insert or update of status, portrait_path on public.characters
for each row
execute function private.ir_sync_character_public_profile();

-- Prevent public API access to full character submissions. Owners and admins retain access.
drop policy if exists "published entries public, drafts owner or admin" on public.entries;
create policy "published non-character entries public, owners and admins" on public.entries
for select to anon, authenticated
using (
  (category <> 'characters' and exists (
    select 1 from public.entry_versions v
    where v.entry_id = public.entries.id and v.status = 'published'
  ))
  or created_by = (select auth.uid())
  or (select private.ir_is_admin())
);

drop policy if exists "published versions public, drafts owner or admin" on public.entry_versions;
create policy "published non-character versions public, owners and admins" on public.entry_versions
for select to anon, authenticated
using (
  (status = 'published' and exists (
    select 1 from public.entries e
    where e.id = public.entry_versions.entry_id and e.category <> 'characters'
  ))
  or created_by = (select auth.uid())
  or (select private.ir_is_admin())
);

-- Storage public reads now rely on the minimal public profile projection, not private submissions.
drop policy if exists "public read published character images" on storage.objects;
create policy "public read approved character portraits" on storage.objects
for select to anon, authenticated
using (
  bucket_id = 'character-images'
  and exists (
    select 1 from public.character_public_profiles p
    where p.portrait_path = storage.objects.name
  )
);
