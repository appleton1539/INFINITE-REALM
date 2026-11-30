-- Break cross-table RLS recursion between entries and entry_versions.
create or replace function private.ir_is_public_noncharacter_entry(p_entry_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
set row_security = 'off'
as $ir_public_entry$
 select exists (
  select 1
  from public.entries e
  join public.entry_versions v on v.entry_id=e.id
  where e.id=p_entry_id
    and e.category<>'characters'::public.ir_category
    and v.status='published'::public.ir_status
 );
$ir_public_entry$;
revoke all on function private.ir_is_public_noncharacter_entry(uuid) from public;
grant execute on function private.ir_is_public_noncharacter_entry(uuid) to anon,authenticated;

drop policy if exists "published non-character entries public, owners and admins" on public.entries;
create policy "published non-character entries public, owners and admins" on public.entries
for select to anon,authenticated
using (
 private.ir_is_public_noncharacter_entry(id)
 or created_by=(select auth.uid())
 or (select private.ir_is_admin())
);

drop policy if exists "published non-character versions public, owners and admins" on public.entry_versions;
create policy "published non-character versions public, owners and admins" on public.entry_versions
for select to anon,authenticated
using (
 (status='published' and private.ir_is_public_noncharacter_entry(entry_id))
 or created_by=(select auth.uid())
 or (select private.ir_is_admin())
);
