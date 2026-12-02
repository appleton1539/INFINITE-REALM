-- Fail-closed guards for source skills that require accumulation thresholds.
-- Prevents ordinary direct-control apply/resistance paths from bypassing
-- a future dedicated accumulation resolver.

do $$
declare
  v_def text;
  v_old text;
  v_new text;
begin
  select pg_get_functiondef('private.ir_apply_control_effect_trusted(uuid,uuid,uuid,text)'::regprocedure)
    into v_def;
  v_old := $anchor$  if not found
     or v_spec.source_kind <> 'spell'
     or v_spec.implementation_status <> 'implemented'$anchor$;
  v_new := $insert$  if found and (v_spec.mechanics ? 'ice_seal_rule'
      or exists (
        select 1
        from jsonb_array_elements(coalesce(v_spec.mechanics->'effect_components','[]'::jsonb)) c(value)
        where c.value ? 'ice_seal_accumulation'
      )) then
    raise exception '此來源技能使用累積門檻，必須經專用累積解析器；一般控制效果入口已拒絕。';
  end if;

  if not found
     or v_spec.source_kind <> 'spell'
     or v_spec.implementation_status <> 'implemented'$insert$;
  if position(v_old in v_def)=0 then
    raise exception 'apply-control guard insertion anchor not found; no change applied';
  end if;
  execute replace(v_def,v_old,v_new);

  select pg_get_functiondef('private.resist_character_control(uuid,integer,integer)'::regprocedure)
    into v_def;
  v_old := $anchor$  if not found or v_effect.character_id<>v_character_id or v_effect.status<>'active' or v_effect.effect_type<>'control' then
    raise exception '控制狀態不存在或已結束。';
  end if;$anchor$;
  v_new := $insert$  if not found or v_effect.character_id<>v_character_id or v_effect.status<>'active' or v_effect.effect_type<>'control' then
    raise exception '控制狀態不存在或已結束。';
  end if;

  if v_effect.source_effect_spec_id is not null and exists (
    select 1 from public.combat_effect_specs s
    where s.id=v_effect.source_effect_spec_id
      and (
        s.mechanics ? 'ice_seal_rule'
        or exists (
          select 1
          from jsonb_array_elements(coalesce(s.mechanics->'effect_components','[]'::jsonb)) c(value)
          where c.value ? 'ice_seal_accumulation'
        )
      )
  ) then
    raise exception '此控制效果屬於累積門檻技能，尚未接入專用抵抗解析器；已拒絕一般重抵抗流程。';
  end if;$insert$;
  if position(v_old in v_def)=0 then
    raise exception 'resist-control guard insertion anchor not found; no change applied';
  end if;
  execute replace(v_def,v_old,v_new);
end $$;

-- Verification
select position('累積門檻' in pg_get_functiondef(
  'private.ir_apply_control_effect_trusted(uuid,uuid,uuid,text)'::regprocedure
)) > 0 as apply_guard_present;

select position('尚未接入專用抵抗解析器' in pg_get_functiondef(
  'private.resist_character_control(uuid,integer,integer)'::regprocedure
)) > 0 as resist_guard_present;
