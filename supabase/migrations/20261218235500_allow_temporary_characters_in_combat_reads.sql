-- Allow approved temporary test-character members to read their own encounter and map data.
create or replace function private.ir_user_in_combat_encounter(p_encounter_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select auth.uid() is not null and exists (
    select 1
    from public.combat_participants cp
    join public.characters c on c.id=cp.character_id
    join public.combat_encounters e on e.id=cp.encounter_id
    where cp.encounter_id=p_encounter_id
      and (
        c.owner_id=auth.uid()
        or (
          c.is_test_character=true
          and exists (
            select 1 from public.instance_members m
            where m.instance_id=e.instance_id
              and m.character_id=c.id
              and m.user_id=auth.uid()
              and m.member_role='player'
              and m.status in ('approved','active','joined')
          )
        )
      )
  );
$$;

drop policy if exists combat_unit_positions_read_participants on public.combat_unit_positions;
create policy combat_unit_positions_read_participants
on public.combat_unit_positions
for select
to authenticated
using (
  exists (
    select 1
    from public.combat_encounters e
    where e.id=combat_unit_positions.encounter_id
      and (
        e.gm_id=(select auth.uid())
        or private.ir_is_admin()
        or exists (
          select 1
          from public.combat_participants cp
          join public.characters c on c.id=cp.character_id
          where cp.encounter_id=e.id
            and (
              c.owner_id=(select auth.uid())
              or (
                c.is_test_character=true
                and exists (
                  select 1 from public.instance_members m
                  where m.instance_id=e.instance_id
                    and m.character_id=c.id
                    and m.user_id=(select auth.uid())
                    and m.member_role='player'
                    and m.status in ('approved','active','joined')
                )
              )
            )
        )
      )
  )
);
