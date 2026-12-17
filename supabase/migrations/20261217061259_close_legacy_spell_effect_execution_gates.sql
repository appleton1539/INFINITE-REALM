create or replace function private.ir_assert_spell_cast_log_ready(p_cast_log_id uuid)
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_snapshot jsonb;
  v_spec_id uuid;
begin
  if p_cast_log_id is null then raise exception '施法紀錄不可為空。'; end if;
  select spell_spec_snapshot into v_snapshot
  from public.spell_cast_logs where id=p_cast_log_id;
  if not found or nullif(v_snapshot->>'source_effect_spec_id','') is null then
    raise exception '施法紀錄缺少可核准的法術規格快照。';
  end if;
  begin
    v_spec_id:=(v_snapshot->>'source_effect_spec_id')::uuid;
  exception when invalid_text_representation then
    raise exception '施法紀錄中的法術規格識別碼格式錯誤。';
  end;
  return private.ir_assert_spell_spec_ready(v_spec_id);
end;
$function$;

revoke all on function private.ir_assert_spell_cast_log_ready(uuid) from public,anon,authenticated;

do $migration$
declare
  v_def text;
  v_old text;
  v_new text;
begin
  v_def:=pg_get_functiondef('private.record_spell_effect(uuid,uuid,text,numeric,integer,text)'::regprocedure);
  v_old:=$old$if not found or v_log.resolution_status<>'success' then raise exception '只有已判定成功的施法可以結算法術效果。'; end if;$old$;
  if position(v_old in v_def)=0 then raise exception 'record_spell_effect marker missing'; end if;
  v_new:=v_old||' perform private.ir_assert_spell_cast_log_ready(p_log_id);';
  v_def:=replace(v_def,v_old,v_new);
  execute v_def;

  v_def:=pg_get_functiondef('private.record_spell_damage_batch(uuid,jsonb)'::regprocedure);
  v_old:=$old$if not found or v_log.resolution_status<>'success' then raise exception '只有已判定成功的施法可以結算傷害。'; end if;$old$;
  if position(v_old in v_def)=0 then raise exception 'record_spell_damage_batch marker missing'; end if;
  v_new:=v_old||' perform private.ir_assert_spell_cast_log_ready(p_log_id);';
  v_def:=replace(v_def,v_old,v_new);
  execute v_def;

  v_def:=pg_get_functiondef('private.create_character_effect(uuid,uuid,text,text,numeric,integer,jsonb)'::regprocedure);
  v_old:=$old$
  if not found or v_log.resolution_status<>'success' then
    raise exception '只能從已判定成功的施法建立狀態。';
  end if;
$old$;
  if position(v_old in v_def)=0 then raise exception 'create_character_effect marker missing'; end if;
  v_new:=v_old||'  perform private.ir_assert_spell_cast_log_ready(p_cast_log_id);'||E'\n';
  v_def:=replace(v_def,v_old,v_new);
  execute v_def;

  v_def:=pg_get_functiondef('private.resolve_spell_cast(uuid,text,text)'::regprocedure);
  v_old:=$old$if not found then raise exception '找不到施法紀錄。'; end if;$old$;
  if position(v_old in v_def)=0 then raise exception 'resolve_spell_cast marker missing'; end if;
  v_new:=v_old||' if p_result=''success'' then perform private.ir_assert_spell_cast_log_ready(p_log_id); end if;';
  v_def:=replace(v_def,v_old,v_new);
  execute v_def;

  v_def:=pg_get_functiondef('private.tick_character_effect(uuid,integer)'::regprocedure);
  v_old:=$old$if not found or v_cast.encounter_id is null then raise exception '狀態來源施法紀錄不存在或未綁定戰鬥。'; end if;$old$;
  if position(v_old in v_def)=0 then raise exception 'tick_character_effect marker missing'; end if;
  v_new:=v_old||' perform private.ir_assert_spell_cast_log_ready(v_cast.id);';
  v_def:=replace(v_def,v_old,v_new);
  execute v_def;

  v_def:=pg_get_functiondef('private.ir_tick_encounter_effects_trusted(uuid,text)'::regprocedure);
  v_old:=$old$
    if not found
       or v_spec.source_kind <> 'spell'
       or v_spec.source_id <> (select scl.spell_id from public.spell_cast_logs scl where scl.id=v_effect.source_cast_log_id)
       or v_spec.implementation_status <> 'implemented'
       or coalesce((v_spec.mechanics->>'execution_allowed')::boolean,false) is not true
       or (private.ir_jsonb_array_has_items_or_missing(v_spec.mechanics->'missing_fields'))
       or jsonb_typeof(v_spec.mechanics->'effect_components') <> 'array' then
      continue;
    end if;
$old$;
  if position(v_old in v_def)=0 then raise exception 'tick_encounter_effects spec gate marker missing'; end if;
  v_new:=v_old||$new$
    begin
      if private.ir_assert_spell_cast_log_ready(v_effect.source_cast_log_id) is distinct from v_spec.id then
        continue;
      end if;
    exception when others then
      continue;
    end;
$new$;
  v_def:=replace(v_def,v_old,v_new);
  execute v_def;
end;
$migration$;
