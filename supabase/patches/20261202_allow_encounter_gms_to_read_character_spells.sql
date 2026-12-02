-- Allow the GM of an active encounter to read the spells learned by its participants.
-- Mirrors the existing encounter-GM read policy for character_techniques.
drop policy if exists "encounter GMs read character spells" on public.character_spells;
create policy "encounter GMs read character spells"
on public.character_spells
for select
to authenticated
using (
  exists (
    select 1
    from public.combat_participants cp
    join public.combat_encounters ce on ce.id=cp.encounter_id
    where cp.character_id=character_spells.character_id
      and ce.gm_id=(select auth.uid())
      and ce.status='active'
  )
);
