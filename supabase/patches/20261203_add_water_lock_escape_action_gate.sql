-- Water Lock (SPELL-WAT-002): attempt the approved escape check at action entry.
-- This patch adds the server-side check only. It does not create bind/Wet rows,
-- enable the spell, implement post-action expiry, or bypass the source readiness gate.

create or replace function private.ir_attempt_water_lock_escape_before_action(
  p_character_id uuid,
  p_action_category text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_effect public.character_effects%rowtype;
  v_cast public.spell_cast_logs%rowtype;
  v_spec public.combat_effect_specs%rowtype;
  v_target_data jsonb;
  v_caster_data jsonb;
  v_target_attr_text text;
  v_caster_attr_text text;
  v_target_attr numeric;
  v_caster_attr numeric;
  v_target_mod integer;
  v_caster_mod integer;
  v_dc integer;
  v_roll integer;
  v_total integer;
  v_count integer;
begin
  if p_character_id is null then
    raise exception '缺少角色 ID，無法執行水之鎖掙脫判定。';
  end if;
  if p_action_category not in ('movement','attack','spellcasting','reactions','dodge') then
    raise exception '不支援的水之鎖行動分類。';
  end if;

  select e.*
    into v_effect
  from public.character_effects e
  join public.combat_effect_specs s on s.id=e.source_effect_spec_id
  where e.character_id=p_character_id
    and e.effect_key='bind'
    and e.effect_type='control'
    and e.status='active'
    and s.source_id='SPELL-WAT-002'
  order by e.created_at,e.id
  limit 1
  for update of e;

  if not found then
    return jsonb_build_object('attempted',false,'reason','no_active_water_lock_bind');
  end if;

  if v_effect.source_cast_log_id is null or v_effect.source_character_id is null then
    raise exception '水之鎖束縛缺少可信施法來源，已拒絕掙脫判定。';
  end if;

  select * into v_spec
  from public.combat_effect_specs
  where id=v_effect.source_effect_spec_id
    and source_id='SPELL-WAT-002';
  if not found
     or v_spec.implementation_status <> 'implemented'
     or v_spec.mechanics->'execution_allowed' is distinct from 'true'::jsonb
     or private.ir_jsonb_array_has_items_or_missing(v_spec.mechanics->'missing_fields') then
    raise exception '水之鎖尚未通過完整實作核准，拒絕執行掙脫判定。';
  end if;

  select * into v_cast
  from public.spell_cast_logs
  where id=v_effect.source_cast_log_id
    and spell_id='SPELL-WAT-002'
    and character_id=v_effect.source_character_id
    and resolution_status='success'
    and encounter_id is not null;
  if not found then
    raise exception '水之鎖施法來源紀錄無效。';
  end if;

  if not exists (
    select 1
    from public.combat_encounters ce
    join public.combat_participants cp
      on cp.encounter_id=ce.id
     and cp.character_id=p_character_id
     and cp.is_active
    where ce.id=v_cast.encounter_id
      and ce.status='active'
  ) then
    raise exception '水之鎖目標不在來源戰鬥的有效參戰名單。';
  end if;

  select character_data into v_target_data
  from public.characters
  where id=p_character_id;
  if not found then raise exception '找不到水之鎖目標角色。'; end if;

  select character_data into v_caster_data
  from public.characters
  where id=v_effect.source_character_id;
  if not found then raise exception '找不到水之鎖施法者。'; end if;

  if jsonb_typeof(v_target_data#>'{attributes,STR}')='object' then
    v_target_attr_text:=v_target_data#>>'{attributes,STR,value}';
  else
    v_target_attr_text:=v_target_data#>>'{attributes,STR}';
  end if;
  if jsonb_typeof(v_caster_data#>'{attributes,INT}')='object' then
    v_caster_attr_text:=v_caster_data#>>'{attributes,INT,value}';
  else
    v_caster_attr_text:=v_caster_data#>>'{attributes,INT}';
  end if;

  if coalesce(v_target_attr_text,'') !~ '^-?[0-9]+([.][0-9]+)?$'
     or coalesce(v_caster_attr_text,'') !~ '^-?[0-9]+([.][0-9]+)?$' then
    raise exception '水之鎖掙脫判定缺少有效的 STR 或施法者 INT 數值。';
  end if;

  v_target_attr:=v_target_attr_text::numeric;
  v_caster_attr:=v_caster_attr_text::numeric;
  v_target_mod:=floor((v_target_attr-10)/2)::integer;
  v_caster_mod:=floor((v_caster_attr-10)/2)::integer;
  v_dc:=10+v_caster_mod;
  v_roll:=private.ir_secure_d20();
  v_total:=v_roll+v_target_mod;

  update public.character_effects
  set metadata=coalesce(metadata,'{}'::jsonb)||jsonb_build_object(
        'escape_attempt_count',coalesce(nullif(metadata->>'escape_attempt_count','')::integer,0)+1,
        'last_escape_attempt',jsonb_build_object(
          'action_category',p_action_category,
          'd20',v_roll,
          'target_STR',v_target_attr,
          'target_STR_modifier',v_target_mod,
          'caster_INT',v_caster_attr,
          'caster_INT_modifier',v_caster_mod,
          'dc',v_dc,
          'total',v_total,
          'success',v_total>=v_dc,
          'attempted_at',now()
        )
      ),
      updated_at=now()
  where id=v_effect.id;

  if v_total>=v_dc then
    update public.character_effects
    set status='cancelled',
        metadata=coalesce(metadata,'{}'::jsonb)||jsonb_build_object('cancel_reason','water_lock_escape_success'),
        updated_at=now()
    where id=v_effect.id and status='active';

    update public.character_effects
    set status='cancelled',
        metadata=coalesce(metadata,'{}'::jsonb)||jsonb_build_object('cancel_reason','water_lock_bind_removed'),
        updated_at=now()
    where character_id=p_character_id
      and source_cast_log_id=v_effect.source_cast_log_id
      and source_effect_spec_id=v_effect.source_effect_spec_id
      and effect_key='wet'
      and effect_type='utility'
      and status='active';

    get diagnostics v_count=row_count;
    return jsonb_build_object(
      'attempted',true,'success',true,'effect_id',v_effect.id,
      'd20',v_roll,'target_modifier',v_target_mod,'dc',v_dc,
      'total',v_total,'wet_sources_removed',v_count
    );
  end if;

  return jsonb_build_object(
    'attempted',true,'success',false,'effect_id',v_effect.id,
    'd20',v_roll,'target_modifier',v_target_mod,'dc',v_dc,'total',v_total,
    'action_category',p_action_category
  );
end;
$function$;

revoke all on function private.ir_attempt_water_lock_escape_before_action(uuid,text) from public,anon,authenticated;

create or replace function private.ir_assert_character_action_allowed(
  p_character_id uuid,
  p_action_category text
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_blocker record;
begin
  if p_character_id is null then
    raise exception '缺少角色 ID，無法檢查行動限制。';
  end if;
  if p_action_category is null or p_action_category not in ('movement','attack','spellcasting','reactions','dodge') then
    raise exception '不支援的行動分類：%',coalesce(p_action_category,'(null)');
  end if;

  perform private.ir_attempt_water_lock_escape_before_action(p_character_id,p_action_category);

  select ce.effect_key,ce.effect_name,ce.metadata->'blocked_actions' as blocked_actions
    into v_blocker
  from public.character_effects ce
  where ce.character_id=p_character_id
    and ce.status='active'
    and ce.effect_type='control'
    and jsonb_typeof(ce.metadata->'blocked_actions')='array'
    and (ce.metadata->'blocked_actions') ?| array['all',p_action_category]
  order by ce.created_at,ce.id
  limit 1;

  if found then
    raise exception '角色受到控制效果「%」限制，無法執行此行動（%）。',
      coalesce(v_blocker.effect_name,v_blocker.effect_key,'未知控制效果'),
      p_action_category;
  end if;
end;
$function$;

revoke all on function private.ir_assert_character_action_allowed(uuid,text) from public,anon,authenticated;
