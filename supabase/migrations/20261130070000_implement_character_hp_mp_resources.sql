create or replace function private.ir_sync_character_resources()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_attributes jsonb := coalesce(new.character_data->'attributes', '{}'::jsonb);
  v_stats jsonb := coalesce(new.character_data->'derived_stats', '{}'::jsonb);
  v_con integer;
  v_int integer;
  v_max_hp integer;
  v_max_mp integer;
  v_current_hp integer;
  v_current_mp integer;
begin
  v_con := greatest(0, least(100, coalesce(
    nullif(regexp_replace(coalesce(v_attributes->'CON'->>'value', v_attributes->>'CON', ''), '[^0-9-]', '', 'g'), '')::integer,
    8
  )));
  v_int := greatest(0, least(100, coalesce(
    nullif(regexp_replace(coalesce(v_attributes->'INT'->>'value', v_attributes->>'INT', ''), '[^0-9-]', '', 'g'), '')::integer,
    8
  )));
  v_max_hp := 20 + v_con * 5;
  v_max_mp := 10 + v_int * 5;

  if tg_op = 'UPDATE' then
    v_current_hp := coalesce(
      nullif(regexp_replace(coalesce(old.character_data->'derived_stats'->>'current_hp', ''), '[^0-9-]', '', 'g'), '')::integer,
      v_max_hp
    );
    v_current_mp := coalesce(
      nullif(regexp_replace(coalesce(old.character_data->'derived_stats'->>'current_mp', ''), '[^0-9-]', '', 'g'), '')::integer,
      v_max_mp
    );
  else
    v_current_hp := v_max_hp;
    v_current_mp := v_max_mp;
  end if;

  v_current_hp := greatest(0, least(v_max_hp, v_current_hp));
  v_current_mp := greatest(0, least(v_max_mp, v_current_mp));

  new.character_data := jsonb_set(
    new.character_data,
    '{derived_stats}',
    v_stats || jsonb_build_object(
      'max_hp', v_max_hp,
      'current_hp', v_current_hp,
      'max_mp', v_max_mp,
      'current_mp', v_current_mp,
      'HP', jsonb_build_object('value', v_max_hp, 'formula', '20 + CON × 5'),
      'MP', jsonb_build_object('value', v_max_mp, 'formula', '10 + INT × 5')
    ),
    true
  );
  return new;
end;
$$;

drop trigger if exists ir_sync_character_resources on public.characters;
create trigger ir_sync_character_resources
before insert or update of character_data on public.characters
for each row execute function private.ir_sync_character_resources();

revoke all on function private.ir_sync_character_resources() from public, anon, authenticated;

update public.characters
set character_data = character_data
where character_data is not null;
