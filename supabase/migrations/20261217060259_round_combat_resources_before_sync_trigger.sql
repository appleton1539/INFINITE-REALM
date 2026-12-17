create or replace function private.ir_sync_character_resources()
returns trigger
language plpgsql
set search_path = ''
as $function$
declare
  v_attributes jsonb := coalesce(new.character_data->'attributes', '{}'::jsonb);
  v_stats jsonb := coalesce(new.character_data->'derived_stats', '{}'::jsonb);
  v_con integer;
  v_int integer;
  v_max_hp integer;
  v_max_mp integer;
  v_current_hp integer;
  v_current_mp integer;
  v_new_hp text;
  v_old_hp text;
  v_new_mp text;
  v_old_mp text;
begin
  v_con := greatest(1,least(100,coalesce(
    nullif(regexp_replace(coalesce(v_attributes->'CON'->>'value',v_attributes->>'CON',''),'[^0-9-]','','g'),'')::integer,8
  )));
  v_int := greatest(0,least(100,coalesce(
    nullif(regexp_replace(coalesce(v_attributes->'INT'->>'value',v_attributes->>'INT',''),'[^0-9-]','','g'),'')::integer,8
  )));
  v_max_hp:=20+v_con*5;
  v_max_mp:=10+v_int*5;

  if tg_op='UPDATE' then
    v_new_hp:=coalesce(v_stats->>'current_hp','');
    v_old_hp:=coalesce(old.character_data->'derived_stats'->>'current_hp','');
    v_new_mp:=coalesce(v_stats->>'current_mp','');
    v_old_mp:=coalesce(old.character_data->'derived_stats'->>'current_mp','');

    if current_setting('ir.allow_character_resource_change',true)='on' then
      v_current_hp:=coalesce(
        case when v_new_hp ~ '^-?[0-9]+([.][0-9]+)?$' then round(v_new_hp::numeric)::integer end,
        case when v_old_hp ~ '^-?[0-9]+([.][0-9]+)?$' then round(v_old_hp::numeric)::integer end,
        v_max_hp
      );
      v_current_mp:=coalesce(
        case when v_new_mp ~ '^-?[0-9]+([.][0-9]+)?$' then round(v_new_mp::numeric)::integer end,
        case when v_old_mp ~ '^-?[0-9]+([.][0-9]+)?$' then round(v_old_mp::numeric)::integer end,
        v_max_mp
      );
    else
      v_current_hp:=coalesce(
        case when v_old_hp ~ '^-?[0-9]+([.][0-9]+)?$' then round(v_old_hp::numeric)::integer end,
        v_max_hp
      );
      v_current_mp:=coalesce(
        case when v_old_mp ~ '^-?[0-9]+([.][0-9]+)?$' then round(v_old_mp::numeric)::integer end,
        v_max_mp
      );
    end if;
  else
    v_current_hp:=v_max_hp;
    v_current_mp:=v_max_mp;
  end if;

  v_current_hp:=greatest(-v_con,least(v_max_hp,v_current_hp));
  v_current_mp:=greatest(0,least(v_max_mp,v_current_mp));

  new.character_data:=jsonb_set(
    new.character_data,
    '{derived_stats}',
    v_stats||jsonb_build_object(
      'max_hp',v_max_hp,
      'current_hp',v_current_hp,
      'max_mp',v_max_mp,
      'current_mp',v_current_mp,
      'HP',jsonb_build_object('value',v_max_hp,'formula','20 + CON × 5'),
      'MP',jsonb_build_object('value',v_max_mp,'formula','10 + INT × 5')
    ),
    true
  );
  return new;
end;
$function$;

do $migration$
declare v_def text;
begin
  v_def:=pg_get_functiondef('private.resolve_combat_damage(uuid,numeric,numeric,text)'::regprocedure);
  if position('v_hp_after := greatest(-v_con, v_hp_before - v_remaining);' in v_def)=0 then
    raise exception 'Generic damage HP rounding marker missing';
  end if;
  v_def:=replace(v_def,'v_hp_after := greatest(-v_con, v_hp_before - v_remaining);',
                        'v_hp_after := greatest(-v_con, round(v_hp_before - v_remaining));');
  execute v_def;

  v_def:=pg_get_functiondef('private.resolve_combat_spell_damage(uuid,uuid,numeric,text)'::regprocedure);
  if position('v_hp_after := greatest(-v_con,v_hp_before-v_remaining);' in v_def)=0 then
    raise exception 'Spell damage HP rounding marker missing';
  end if;
  v_def:=replace(v_def,'v_hp_after := greatest(-v_con,v_hp_before-v_remaining);',
                        'v_hp_after := greatest(-v_con,round(v_hp_before-v_remaining));');
  execute v_def;

  v_def:=pg_get_functiondef('private.record_spell_effect(uuid,uuid,text,numeric,integer,text)'::regprocedure);
  if position('v_next:=greatest(-v_con,v_current-v_remaining);' in v_def)=0
     or position('v_next:=least(v_max,v_current+coalesce(p_amount,0));' in v_def)=0 then
    raise exception 'Spell effect HP rounding markers missing';
  end if;
  v_def:=replace(v_def,'v_next:=greatest(-v_con,v_current-v_remaining);',
                        'v_next:=greatest(-v_con,round(v_current-v_remaining));');
  v_def:=replace(v_def,'v_next:=least(v_max,v_current+coalesce(p_amount,0));',
                        'v_next:=least(v_max,round(v_current+coalesce(p_amount,0)));');
  execute v_def;
end;
$migration$;
