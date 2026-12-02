-- Route combat damage settlement through the shared mitigation calculator.
-- Attack logs currently have no trusted damage-type field, so attacks use
-- physical damage. The legacy spellcasting branch remains non_elemental until
-- spell damage is moved to the spell-spec-driven resolver.
-- The existing shield -> HP -> damage-event/retest sequence is preserved.

do $migration$
declare
  v_oid regprocedure := 'private.resolve_combat_damage(uuid,numeric,numeric,text)'::regprocedure;
  v_def text;
  v_old text;
  v_new text;
begin
  v_def := pg_get_functiondef(v_oid);

  v_old := '  v_damage_event jsonb;';
  v_new := '  v_damage_event jsonb;' || E'\n' || '  v_mitigation jsonb;';
  if position(v_old in v_def)=0 then
    raise exception '找不到 damage_event 宣告位置，停止更新。';
  end if;
  v_def := replace(v_def,v_old,v_new);

  v_old := '  v_mitigated := greatest(0, p_raw_damage - v_total_armor);';
  v_new := $replacement$
  v_mitigation := private.ir_calculate_damage_mitigation(
    v_target_data,
    case when v_log.action_type='attack' then 'physical' else 'non_elemental' end,
    p_raw_damage,
    v_total_armor
  );
  v_mitigated := (v_mitigation->>'post_armor_damage')::numeric;
$replacement$;
  if position(v_old in v_def)=0 then
    raise exception '找不到原護甲計算位置，停止更新。';
  end if;
  v_def := replace(v_def,v_old,v_new);

  v_old := '          ''post_armor_damage'', v_mitigated,';
  v_new := '          ''damage_mitigation'', v_mitigation,' || E'\n' ||
           '          ''post_armor_damage'', v_mitigated,';
  if position(v_old in v_def)=0 then
    raise exception '找不到 damage_resolution JSON 位置，停止更新。';
  end if;
  v_def := replace(v_def,v_old,v_new);

  v_old := '    ''post_armor_damage'', v_mitigated,';
  v_new := '    ''damage_mitigation'', v_mitigation,' || E'\n' ||
           '    ''post_armor_damage'', v_mitigated,';
  if position(v_old in v_def)=0 then
    raise exception '找不到回傳 JSON 位置，停止更新。';
  end if;
  v_def := replace(v_def,v_old,v_new);

  execute v_def;
end
$migration$;
