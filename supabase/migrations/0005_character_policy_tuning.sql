-- Split public read and administrator write policies to avoid overlapping SELECT policies.
drop policy if exists "admins manage public character profile fields" on public.character_public_profiles;
create policy "admins insert public character profile fields" on public.character_public_profiles
for insert to authenticated with check ((select private.ir_is_admin()));
create policy "admins update public character profile fields" on public.character_public_profiles
for update to authenticated using ((select private.ir_is_admin()))
with check ((select private.ir_is_admin()));
create policy "admins delete public character profile fields" on public.character_public_profiles
for delete to authenticated using ((select private.ir_is_admin()));

create index if not exists characters_approved_by_idx on public.characters(approved_by);
