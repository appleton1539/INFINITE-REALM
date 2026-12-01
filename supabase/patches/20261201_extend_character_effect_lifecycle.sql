-- 2026-12-01: add typed server-managed effect lifecycle fields.
-- Existing rows remain valid (new source/effect references are nullable).
-- This is data-model groundwork only; no resolver or player write access is added.

alter table public.character_effects
  add column if not exists effect_key text,
  add column if not exists source_effect_spec_id uuid,
  add column if not exists source_character_id uuid,
  add column if not exists source_instance_id uuid,
  add column if not exists stack_count integer not null default 1,
  add column if not exists stack_policy text not null default 'no_stack',
  add column if not exists tick_timing text not null default 'none',
  add column if not exists next_tick_round integer,
  add column if not exists resistance_attribute text,
  add column if not exists resistance_dc integer;

do $$
begin
  if not exists (select 1 from pg_constraint where conname='character_effects_effect_key_fkey' and conrelid='public.character_effects'::regclass) then
    alter table public.character_effects add constraint character_effects_effect_key_fkey
      foreign key (effect_key) references public.combat_effect_definitions(effect_key)
      on update cascade on delete restrict;
  end if;
  if not exists (select 1 from pg_constraint where conname='character_effects_source_effect_spec_id_fkey' and conrelid='public.character_effects'::regclass) then
    alter table public.character_effects add constraint character_effects_source_effect_spec_id_fkey
      foreign key (source_effect_spec_id) references public.combat_effect_specs(id)
      on update cascade on delete restrict;
  end if;
  if not exists (select 1 from pg_constraint where conname='character_effects_source_character_id_fkey' and conrelid='public.character_effects'::regclass) then
    alter table public.character_effects add constraint character_effects_source_character_id_fkey
      foreign key (source_character_id) references public.characters(id) on delete set null;
  end if;
  if not exists (select 1 from pg_constraint where conname='character_effects_stack_count_check' and conrelid='public.character_effects'::regclass) then
    alter table public.character_effects add constraint character_effects_stack_count_check check (stack_count between 1 and 99);
  end if;
  if not exists (select 1 from pg_constraint where conname='character_effects_stack_policy_check' and conrelid='public.character_effects'::regclass) then
    alter table public.character_effects add constraint character_effects_stack_policy_check check (stack_policy in ('no_stack','refresh','replace','stack','independent'));
  end if;
  if not exists (select 1 from pg_constraint where conname='character_effects_tick_timing_check' and conrelid='public.character_effects'::regclass) then
    alter table public.character_effects add constraint character_effects_tick_timing_check check (tick_timing in ('none','start_of_target_turn','end_of_target_turn','start_of_round','end_of_round','on_trigger'));
  end if;
  if not exists (select 1 from pg_constraint where conname='character_effects_next_tick_round_check' and conrelid='public.character_effects'::regclass) then
    alter table public.character_effects add constraint character_effects_next_tick_round_check check (next_tick_round is null or next_tick_round >= 0);
  end if;
  if not exists (select 1 from pg_constraint where conname='character_effects_resistance_attribute_check' and conrelid='public.character_effects'::regclass) then
    alter table public.character_effects add constraint character_effects_resistance_attribute_check check (resistance_attribute is null or resistance_attribute in ('STR','DEX','CON','INT','WIS','CHA','LUK','WIL'));
  end if;
  if not exists (select 1 from pg_constraint where conname='character_effects_resistance_dc_check' and conrelid='public.character_effects'::regclass) then
    alter table public.character_effects add constraint character_effects_resistance_dc_check check (resistance_dc is null or resistance_dc between 1 and 1000);
  end if;
end $$;

-- Index the newly added foreign-key columns for referential checks and lookups.
create index if not exists character_effects_effect_key_idx
  on public.character_effects (effect_key);
create index if not exists character_effects_source_effect_spec_idx
  on public.character_effects (source_effect_spec_id);
create index if not exists character_effects_source_character_idx
  on public.character_effects (source_character_id);
