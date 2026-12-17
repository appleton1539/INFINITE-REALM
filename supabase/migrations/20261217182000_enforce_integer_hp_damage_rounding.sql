-- HP is integer-only. Damage and mitigation may be fractional internally, but persisted HP
-- and the reported hp_damage must reflect the rounded HP delta.
do $migration$
declare
  v_ddl text;
  v_old text;
  v_new text;
begin
  select pg_get_functiondef('private.resolve_combat_damage(uuid,numeric,numeric,text)'::regprocedure)
  into v_ddl;

  v_old := $old$v_hp_before := coalesce(
    (v_target_data #>> '{derived_stats,current_hp}')::numeric,
    (v_target_data #>> '{derived_stats,HP,value}')::numeric,
    0
  );$old$;
  v_new := $new$v_hp_before := round(coalesce(
    (v_target_data #>> '{derived_stats,current_hp}')::numeric,
    (v_target_data #>> '{derived_stats,HP,value}')::numeric,
    0
  ));$new$;
  if position(v_old in v_ddl)=0 then raise exception 'Could not locate HP input expression'; end if;
  v_ddl := replace(v_ddl,v_old,v_new);

  v_old := $old$        '，HP 扣除 ', v_remaining,$old$;
  v_new := $new$        '，HP 扣除 ', greatest(0,v_hp_before-v_hp_after),$new$;
  if position(v_old in v_ddl)=0 then raise exception 'Could not locate damage detail expression'; end if;
  v_ddl := replace(v_ddl,v_old,v_new);

  v_old := $old$          'damage_mitigation', v_mitigation,
          'damage_mitigation', v_mitigation,
    
'post_armor_damage', v_mitigated,$old$;
  v_new := $new$          'damage_mitigation', v_mitigation,
          'post_armor_damage', v_mitigated,$new$;
  if position(v_old in v_ddl)=0 then raise exception 'Could not locate duplicate damage_mitigation JSON key'; end if;
  v_ddl := replace(v_ddl,v_old,v_new);

  v_old := $old$          'hp_damage', v_remaining,$old$;
  v_new := $new$          'post_shield_damage', v_remaining,
          'hp_damage', greatest(0,v_hp_before-v_hp_after),$new$;
  if position(v_old in v_ddl)=0 then raise exception 'Could not locate action log hp_damage'; end if;
  v_ddl := replace(v_ddl,v_old,v_new);

  v_old := $old$    'hp_damage', v_remaining,$old$;
  v_new := $new$    'post_shield_damage', v_remaining,
    'hp_damage', greatest(0,v_hp_before-v_hp_after),$new$;
  if position(v_old in v_ddl)=0 then raise exception 'Could not locate returned hp_damage'; end if;
  v_ddl := replace(v_ddl,v_old,v_new);

  execute v_ddl;
end
$migration$;
