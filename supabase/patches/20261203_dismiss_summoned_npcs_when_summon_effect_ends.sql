-- INFINITE REALM: Dismiss summoned NPC combat participants when their summon effect ends.
-- Trusted summon executors must store summoned_character_ids as a JSON array
-- of character UUIDs on the summon effect metadata.
create or replace function private.ir_dismiss_summoned_npcs_on_effect_end()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_ids uuid[];
begin
  if old.status <> 'active'
     or new.status not in ('expired','cancelled')
     or not (
       old.effect_type='summon'
       or exists (
         select 1 from public.combat_effect_definitions d
         where d.effect_key=old.effect_key and d.effect_family='summon'
       )
     )
     or jsonb_typeof(old.metadata->'summoned_character_ids') is distinct from 'array'
     or old.source_character_id is null then
    return new;
  end if;

  -- Malformed identifiers are ignored rather than preventing effect termination.
  select coalesce(array_agg(x.id),array[]::uuid[])
    into v_ids
  from (
    select value as id_text
    from jsonb_array_elements_text(old.metadata->'summoned_character_ids')
  ) s
  join lateral (
    select s.id_text::uuid as id
    where s.id_text ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  ) x on true;

  if cardinality(v_ids)=0 then return new; end if;

  -- Only dismiss NPCs in the summoner's same active encounter.
  update public.combat_participants summoned
     set is_active=false,
         current_action_points=0
    from public.characters npc,
         public.combat_participants summoner,
         public.combat_encounters encounter
   where summoned.character_id=any(v_ids)
     and npc.id=summoned.character_id
     and npc.is_npc=true
     and summoned.encounter_id=summoner.encounter_id
     and summoner.character_id=old.source_character_id
     and summoner.is_active
     and encounter.id=summoned.encounter_id
     and encounter.status='active'
     and (
       old.source_instance_id is null
       or encounter.instance_id=old.source_instance_id
     )
     and summoned.is_active;

  return new;
end;
$function$;

revoke all on function private.ir_dismiss_summoned_npcs_on_effect_end() from public, anon, authenticated;

drop trigger if exists trg_ir_dismiss_summoned_npcs_on_effect_end on public.character_effects;
create trigger trg_ir_dismiss_summoned_npcs_on_effect_end
after update of status on public.character_effects
for each row
when (old.status='active' and new.status in ('expired','cancelled'))
execute function private.ir_dismiss_summoned_npcs_on_effect_end();
