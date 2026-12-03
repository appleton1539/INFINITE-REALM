-- INFINITE REALM: End all active effects on death and dismiss summons owned by the dead character.
-- Summons persist only when the source contract explicitly stores
-- metadata.persist_after_source_death as the JSON boolean true.
create or replace function private.ir_cancel_effects_on_character_death()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if coalesce((new.character_data#>>'{derived_stats,dead}')::boolean,false)
     and not coalesce((old.character_data#>>'{derived_stats,dead}')::boolean,false) then

    update public.character_effects ce
       set status='expired',
           remaining_rounds=0,
           metadata=coalesce(ce.metadata,'{}'::jsonb)||jsonb_build_object(
             'termination_reason','character_death',
             'terminated_at',now(),
             'termination_note','角色正式死亡，持續效果立即終止。'
           ),
           updated_at=now()
     where ce.character_id=new.id
       and ce.status='active'
       and not (
         (ce.effect_type='summon'
          or exists (
            select 1 from public.combat_effect_definitions d
            where d.effect_key=ce.effect_key and d.effect_family='summon'
          ))
         and ce.metadata->'persist_after_source_death' = 'true'::jsonb
       );

    update public.character_effects ce
       set status='expired',
           remaining_rounds=0,
           metadata=coalesce(ce.metadata,'{}'::jsonb)||jsonb_build_object(
             'termination_reason','summoner_death',
             'terminated_at',now(),
             'termination_note','召喚者正式死亡，召喚物消失。'
           ),
           updated_at=now()
     where ce.source_character_id=new.id
       and ce.status='active'
       and (
         ce.effect_type='summon'
         or exists (
           select 1 from public.combat_effect_definitions d
           where d.effect_key=ce.effect_key and d.effect_family='summon'
         )
       )
       and ce.metadata->'persist_after_source_death' is distinct from 'true'::jsonb;

    update public.combat_participants cp
       set current_action_points=0
      from public.combat_encounters ce
     where cp.character_id=new.id
       and cp.encounter_id=ce.id
       and ce.status='active';
  end if;
  return new;
end;
$function$;
