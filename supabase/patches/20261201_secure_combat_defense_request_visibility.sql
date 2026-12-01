drop policy if exists "combat defense requests visible to defender and GM" on public.combat_defense_requests;
drop policy if exists combat_defense_requests_read_participants on public.combat_defense_requests;
create policy combat_defense_requests_read_participants
on public.combat_defense_requests
for select
to authenticated
using (
  exists (
    select 1 from public.characters c
    where c.id = combat_defense_requests.defender_character_id
      and c.owner_id = (select auth.uid())
  )
  or exists (
    select 1 from public.characters c
    where c.id = combat_defense_requests.attacker_character_id
      and c.owner_id = (select auth.uid())
  )
  or exists (
    select 1 from public.combat_encounters e
    where e.id = combat_defense_requests.encounter_id
      and e.gm_id = (select auth.uid())
  )
  or exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role in ('admin','super_admin')
  )
);
