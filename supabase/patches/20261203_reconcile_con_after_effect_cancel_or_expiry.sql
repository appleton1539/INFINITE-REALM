-- INFINITE REALM: Reconcile effective CON and HP/death state when a CON modifier ends.
-- Covers both explicit cancellation (e.g. cleanse) and natural expiry.
create or replace function private.ir_reconcile_con_after_effect_end()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_data jsonb;
  v_con numeric;
  v_hp numeric;
  v_was_dead boolean;
  v_is_dead boolean;
begin
  if old.status <> 'active'
     or new.status not in ('cancelled','expired')
     or old.effect_type not in ('buff','debuff')
     or jsonb_typeof(old.metadata->'attribute_modifiers') is distinct from 'object'
     or not (old.metadata->'attribute_modifiers' ? 'CON') then
    return new;
  end if;

  select c.character_data into v_data
  from public.characters c
  where c.id = old.character_id and c.status = 'active'
  for update;
  if not found then return new; end if;

  v_con := greatest(1, private.ir_get_effective_character_attribute(old.character_id, 'CON'));
  v_hp := coalesce(
    (v_data #>> '{derived_stats,current_hp}')::numeric,
    (v_data #>> '{derived_stats,HP,value}')::numeric,
    0
  );
  v_was_dead := coalesce((v_data #>> '{derived_stats,dead}')::boolean, false);
  v_is_dead := v_was_dead or v_hp <= -v_con;

  perform set_config('ir.allow_character_resource_change', 'on', true);
  update public.characters
  set character_data = jsonb_set(
    jsonb_set(
      jsonb_set(character_data, '{derived_stats,incapacitated}', to_jsonb((not v_is_dead) and v_hp <= 0), true),
      '{derived_stats,dead}', to_jsonb(v_is_dead), true
    ),
    '{derived_stats,death_threshold}', to_jsonb(-v_con), true
  )
  where id = old.character_id;
  return new;
end;
$function$;

revoke all on function private.ir_reconcile_con_after_effect_end() from public, anon, authenticated;

drop trigger if exists trg_ir_reconcile_con_after_effect_end on public.character_effects;
create trigger trg_ir_reconcile_con_after_effect_end
after update of status on public.character_effects
for each row
when (old.status = 'active' and new.status in ('cancelled','expired'))
execute function private.ir_reconcile_con_after_effect_end();
