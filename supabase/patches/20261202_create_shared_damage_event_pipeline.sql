-- Shared server-side combat damage event pipeline.
-- Qualification: positive damage after armor mitigation, before shield absorption.
-- Thus a fully shield-absorbed hit still produces an event and can trigger after_any_damage retests.

create table if not exists private.combat_damage_events (
  id uuid primary key default gen_random_uuid(),
  encounter_id uuid,
  target_character_id uuid not null,
  source_type text not null check (source_type in ('attack','spell','dot','legacy_spell','other')),
  source_action_log_id uuid,
  source_cast_log_id uuid,
  source_effect_id uuid,
  raw_damage numeric not null check (raw_damage >= 0),
  post_armor_damage numeric not null check (post_armor_damage > 0),
  shield_absorbed numeric not null default 0 check (shield_absorbed >= 0),
  hp_damage numeric not null default 0 check (hp_damage >= 0),
  hp_before numeric,
  hp_after numeric,
  created_by uuid,
  created_at timestamptz not null default now(),
  metadata jsonb not null default '{}'::jsonb
);

create index if not exists combat_damage_events_target_created_idx
  on private.combat_damage_events (target_character_id, created_at desc);
create index if not exists combat_damage_events_encounter_created_idx
  on private.combat_damage_events (encounter_id, created_at desc)
  where encounter_id is not null;

create table if not exists private.combat_damage_effect_retests (
  id uuid primary key default gen_random_uuid(),
  damage_event_id uuid not null references private.combat_damage_events(id) on delete cascade,
  effect_id uuid not null references public.character_effects(id) on delete restrict,
  target_character_id uuid not null,
  d20 integer not null check (d20 between 1 and 20),
  attribute_name text not null,
  attribute_value numeric not null,
  attribute_modifier integer not null,
  skill_bonus integer not null default 0,
  situational_modifier integer not null default 0,
  total integer not null,
  dc integer not null,
  resisted boolean not null,
  effect_status_after text not null,
  created_at timestamptz not null default now(),
  unique (damage_event_id, effect_id)
);

create index if not exists combat_damage_effect_retests_effect_created_idx
  on private.combat_damage_effect_retests (effect_id, created_at desc);

alter table private.combat_damage_events enable row level security;
alter table private.combat_damage_effect_retests enable row level security;
revoke all on private.combat_damage_events from public, anon, authenticated;
revoke all on private.combat_damage_effect_retests from public, anon, authenticated;

CREATE OR REPLACE FUNCTION private.ir_record_damage_event_and_retest(p_target_character_id uuid, p_encounter_id uuid, p_source_type text, p_source_action_log_id uuid, p_source_cast_log_id uuid, p_source_effect_id uuid, p_raw_damage numeric, p_post_armor_damage numeric, p_shield_absorbed numeric, p_hp_damage numeric, p_hp_before numeric, p_hp_after numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := auth.uid();
  v_target_data jsonb;
  v_event_id uuid;
  v_effect public.character_effects%rowtype;
  v_spec public.combat_effect_specs%rowtype;
  v_component jsonb;
  v_runtime jsonb;
  v_attr numeric;
  v_mod integer;
  v_skill integer;
  v_bonus integer;
  v_dc integer;
  v_roll integer;
  v_total integer;
  v_success boolean;
  v_history jsonb;
  v_status text;
  v_retests jsonb := '[]'::jsonb;
  v_count integer := 0;
begin
  if v_user is null then raise exception '請先登入。'; end if;
  if p_target_character_id is null
     or coalesce(p_source_type,'') not in ('attack','spell','dot','legacy_spell','other')
     or p_raw_damage is null or p_raw_damage < 0
     or p_post_armor_damage is null or p_post_armor_damage < 0
     or p_shield_absorbed is null or p_shield_absorbed < 0
     or p_hp_damage is null or p_hp_damage < 0 then
    raise exception '傷害事件參數不合法。';
  end if;
  if p_post_armor_damage = 0 then
    return jsonb_build_object('damage_event_id',null,'triggered_retests',0,'retests','[]'::jsonb,'skipped_reason','no_post_armor_damage');
  end if;
  if p_shield_absorbed + p_hp_damage > p_post_armor_damage then
    raise exception '護盾吸收與 HP 傷害不可超過護甲後傷害。';
  end if;

  insert into private.combat_damage_events(
    encounter_id,target_character_id,source_type,
    source_action_log_id,source_cast_log_id,source_effect_id,
    raw_damage,post_armor_damage,shield_absorbed,hp_damage,
    hp_before,hp_after,created_by
  ) values (
    p_encounter_id,p_target_character_id,p_source_type,
    p_source_action_log_id,p_source_cast_log_id,p_source_effect_id,
    p_raw_damage,p_post_armor_damage,p_shield_absorbed,p_hp_damage,
    p_hp_before,p_hp_after,v_user
  ) returning id into v_event_id;

  select c.character_data into v_target_data
  from public.characters c
  where c.id=p_target_character_id;
  if not found then raise exception '傷害事件目標角色不存在。'; end if;

  if p_encounter_id is null
     or not exists (select 1 from public.combat_encounters e where e.id=p_encounter_id and e.status='active')
     or private.character_is_dead(p_target_character_id) then
    return jsonb_build_object('damage_event_id',v_event_id,'triggered_retests',0,'retests','[]'::jsonb,'skipped_reason','encounter_inactive_or_target_dead');
  end if;

  for v_effect in
    select ce.*
    from public.character_effects ce
    where ce.character_id=p_target_character_id
      and ce.effect_type='control'
      and ce.status='active'
      and ce.effect_key is not null
      and ce.source_effect_spec_id is not null
      and ce.resistance_attribute in ('STR','DEX','CON','INT','WIS','CHA','LUK','WIL')
      and ce.resistance_dc between 1 and 1000 and ce.remaining_rounds > 0
    order by ce.id
    for update
  loop
    select * into v_spec
    from public.combat_effect_specs s
    where s.id=v_effect.source_effect_spec_id;

    if not found
       or v_spec.source_kind <> 'spell'
       or v_effect.source_cast_log_id is null
       or v_spec.source_id <> (select scl.spell_id from public.spell_cast_logs scl where scl.id=v_effect.source_cast_log_id)
       or (select scl.encounter_id from public.spell_cast_logs scl where scl.id=v_effect.source_cast_log_id) is distinct from p_encounter_id
       or v_spec.implementation_status <> 'implemented'
       or coalesce((v_spec.mechanics->>'execution_allowed')::boolean,false) is not true
       or private.ir_jsonb_array_has_items_or_missing(v_spec.mechanics->'missing_fields')
       or jsonb_typeof(v_spec.mechanics->'effect_components') is distinct from 'array' then
      continue;
    end if;

    select e.value into v_component
    from jsonb_array_elements(v_spec.mechanics->'effect_components') e(value)
    where e.value->>'effect_key'=v_effect.effect_key
    limit 1;

    if v_component is null
       or private.ir_jsonb_array_has_items_or_missing(v_component->'missing_fields') then
      continue;
    end if;

    v_runtime := v_component->'runtime';
    if jsonb_typeof(v_runtime) is distinct from 'object'
       or v_runtime->>'retest_rule' is distinct from 'after_any_damage'
       or v_runtime->>'resistance_attribute' is distinct from v_effect.resistance_attribute
       or jsonb_typeof(v_runtime->'resistance_dc') is distinct from 'number'
       or (v_runtime->>'resistance_dc')::numeric <> v_effect.resistance_dc then
      continue;
    end if;

    if exists (
      select 1 from private.combat_damage_effect_retests r
      where r.damage_event_id=v_event_id and r.effect_id=v_effect.id
    ) then
      continue;
    end if;

    if jsonb_typeof(v_target_data#>'{attributes}') is distinct from 'object' then
      raise exception '目標角色缺少 attributes，無法進行受傷後抵抗。';
    end if;

    if jsonb_typeof(v_target_data#>'{attributes}'->v_effect.resistance_attribute)='object' then
      v_attr := (v_target_data#>'{attributes}'->v_effect.resistance_attribute->>'value')::numeric;
    else
      v_attr := (v_target_data#>>array['attributes',v_effect.resistance_attribute])::numeric;
    end if;
    if v_attr is null then raise exception '目標角色缺少抵抗屬性。'; end if;

    v_skill := coalesce((v_effect.metadata->>'resistance_skill_bonus')::integer,0);
    v_bonus := coalesce((v_effect.metadata->>'resistance_modifier')::integer,0);
    v_dc := v_effect.resistance_dc;
    v_roll := private.ir_secure_d20();
    v_mod := floor((v_attr-10)/2)::integer;
    v_total := v_roll+v_mod+v_skill+v_bonus;
    v_success := v_total>=v_dc;
    v_status := case when v_success then 'cancelled' else 'active' end;

    v_history := coalesce(v_effect.metadata->'resistance_history','[]'::jsonb)
      || jsonb_build_array(jsonb_build_object(
        'trigger','after_any_damage',
        'damage_event_id',v_event_id,
        'd20',v_roll,'attribute',v_effect.resistance_attribute,
        'attribute_value',v_attr,'attribute_modifier',v_mod,
        'skill_bonus',v_skill,'situational_modifier',v_bonus,
        'total',v_total,'dc',v_dc,'success',v_success
      ));

    update public.character_effects
    set metadata=metadata||jsonb_build_object(
          'resistance_history',v_history,
          'last_resistance_check',jsonb_build_object(
            'trigger','after_any_damage','damage_event_id',v_event_id,
            'd20',v_roll,'total',v_total,'dc',v_dc,'success',v_success
          )
        ),
        status=v_status,
        updated_at=now(),
        last_tick_at=now()
    where id=v_effect.id and status='active';

    insert into private.combat_damage_effect_retests(
      damage_event_id,effect_id,target_character_id,d20,
      attribute_name,attribute_value,attribute_modifier,
      skill_bonus,situational_modifier,total,dc,resisted,effect_status_after
    ) values (
      v_event_id,v_effect.id,p_target_character_id,v_roll,
      v_effect.resistance_attribute,v_attr,v_mod,
      v_skill,v_bonus,v_total,v_dc,v_success,v_status
    );

    v_count := v_count+1;
    v_retests := v_retests||jsonb_build_array(jsonb_build_object(
      'effect_id',v_effect.id,'effect_key',v_effect.effect_key,
      'd20',v_roll,'attribute',v_effect.resistance_attribute,
      'total',v_total,'dc',v_dc,'resisted',v_success,'status',v_status
    ));
  end loop;

  return jsonb_build_object(
    'damage_event_id',v_event_id,
    'triggered_retests',v_count,
    'retests',v_retests
  );
end;
$function$
;

CREATE OR REPLACE FUNCTION private.ir_tick_encounter_effects_trusted(p_encounter_id uuid, p_phase text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := auth.uid();
  v_role text;
  v_encounter public.combat_encounters%rowtype;
  v_effect public.character_effects%rowtype;
  v_spec public.combat_effect_specs%rowtype;
  v_definition public.combat_effect_definitions%rowtype;
  v_component jsonb;
  v_runtime jsonb;
  v_character public.characters%rowtype;
  v_current numeric;
  v_max numeric;
  v_con numeric;
  v_damage numeric;
  v_remaining numeric;
  v_absorbed numeric;
  v_shield public.character_effects%rowtype;
  v_shield_take numeric;
  v_next numeric;
  v_processed integer := 0;
  v_results jsonb := '[]'::jsonb;
  v_damage_event jsonb;
begin
  if v_user is null then raise exception '請先登入。'; end if;
  if p_phase is null or p_phase not in ('start_of_round','end_of_round') then
    raise exception '結算階段不合法。';
  end if;
  select p.role::text into v_role from public.profiles p where p.id=v_user;
  if coalesce(v_role,'') not in ('gm','admin','super_admin') then
    raise exception '只有 GM 或管理員可以結算效果。';
  end if;

  select * into v_encounter
  from public.combat_encounters
  where id=p_encounter_id
  for update;
  if not found or v_encounter.status <> 'active' then
    raise exception '戰鬥不存在或已結束。';
  end if;
  if coalesce(v_role,'') not in ('admin','super_admin') and v_encounter.gm_id <> v_user then
    raise exception '只有本場 GM 可以結算效果。';
  end if;

  for v_effect in
    select ce.*
    from public.character_effects ce
    join public.spell_cast_logs scl on scl.id=ce.source_cast_log_id
    where scl.encounter_id=v_encounter.id
      and ce.status='active'
      and ce.effect_key is not null
      and ce.source_effect_spec_id is not null
      and ce.tick_timing=p_phase
      and ce.last_tick_round < v_encounter.round_number
      and ce.remaining_rounds > 0
    order by ce.created_at,ce.id
    for update of ce
  loop
    if not exists (
      select 1 from public.character_effects ce2
      where ce2.id=v_effect.id and ce2.status='active'
    ) then
      continue;
    end if;

    select * into v_spec
    from public.combat_effect_specs
    where id=v_effect.source_effect_spec_id;
    if not found
       or v_spec.source_kind <> 'spell'
       or v_spec.source_id <> (select scl.spell_id from public.spell_cast_logs scl where scl.id=v_effect.source_cast_log_id)
       or v_spec.implementation_status <> 'implemented'
       or coalesce((v_spec.mechanics->>'execution_allowed')::boolean,false) is not true
       or (private.ir_jsonb_array_has_items_or_missing(v_spec.mechanics->'missing_fields'))
       or jsonb_typeof(v_spec.mechanics->'effect_components') <> 'array' then
      continue;
    end if;

    select e.value into v_component
    from jsonb_array_elements(v_spec.mechanics->'effect_components') e(value)
    where e.value->>'effect_key'=v_effect.effect_key
    limit 1;
    if v_component is null
       or (private.ir_jsonb_array_has_items_or_missing(v_component->'missing_fields')) then
      continue;
    end if;
    v_runtime := v_component->'runtime';
    if jsonb_typeof(v_runtime) is distinct from 'object'
       or v_runtime->>'tick_timing' is distinct from p_phase
       or v_runtime->>'effect_type' is distinct from v_effect.effect_type
       or jsonb_typeof(v_runtime->'amount') is distinct from 'number'
       or (v_runtime->>'amount')::numeric <> v_effect.amount
       or (v_effect.effect_type='dot' and (coalesce(v_runtime->>'resolver','')<>'generic_non_elemental_dot_v1' or coalesce(v_runtime->>'damage_type','')<>'non_elemental'))
       or (v_effect.effect_type='hot' and coalesce(v_runtime->>'resolver','')<>'generic_hot_v1') then
      continue;
    end if;
    select * into v_definition from public.combat_effect_definitions d where d.effect_key=v_effect.effect_key;
    if not found or exists (select 1 from unnest(v_definition.required_parameters) rp where not (v_runtime ? rp) or jsonb_typeof(v_runtime->rp) is null or jsonb_typeof(v_runtime->rp)='null') then
      continue;
    end if;

    select * into v_character
    from public.characters
    where id=v_effect.character_id
    for update;
    if not found then
      update public.character_effects set status='cancelled',updated_at=now()
      where id=v_effect.id;
      continue;
    end if;
    if coalesce((v_character.character_data#>>'{derived_stats,dead}')::boolean,false) then
      update public.character_effects set status='cancelled',updated_at=now()
      where id=v_effect.id and status='active';
      continue;
    end if;

    v_current := coalesce(
      (v_character.character_data#>>'{derived_stats,current_hp}')::numeric,
      (v_character.character_data#>>'{derived_stats,HP,value}')::numeric,0
    );
    v_max := coalesce(
      (v_character.character_data#>>'{derived_stats,max_hp}')::numeric,
      (v_character.character_data#>>'{derived_stats,HP,max}')::numeric,v_current
    );
    v_con := greatest(1,coalesce(
      (v_character.character_data#>>'{attributes,CON,value}')::numeric,
      (v_character.character_data#>>'{attributes,CON}')::numeric,10
    ));
    v_next := v_current;
    v_absorbed := 0;

    if v_effect.effect_type='dot' then
      v_damage := v_effect.amount * v_effect.stack_count;
      v_remaining := v_damage;
      for v_shield in
        select * from public.character_effects
        where character_id=v_effect.character_id
          and effect_type='shield' and status='active' and amount>0
        order by created_at,id
        for update
      loop
        exit when v_remaining<=0;
        v_shield_take := least(v_remaining,v_shield.amount);
        update public.character_effects
        set amount=amount-v_shield_take,
            status=case when amount-v_shield_take<=0 then 'expired' else 'active' end,
            updated_at=now()
        where id=v_shield.id;
        v_remaining := v_remaining-v_shield_take;
        v_absorbed := v_absorbed+v_shield_take;
      end loop;
      v_next := greatest(-v_con,v_current-v_remaining);
    elsif v_effect.effect_type='hot' then
      v_next := least(v_max,v_current+v_effect.amount*v_effect.stack_count);
    end if;

    if v_effect.effect_type in ('dot','hot') then
      perform set_config('ir.allow_character_resource_change','on',true);
      update public.characters
      set character_data=jsonb_set(
        jsonb_set(
          jsonb_set(
            jsonb_set(character_data,'{derived_stats,current_hp}',to_jsonb(v_next),true),
            '{derived_stats,incapacitated}',to_jsonb(v_next<=0 and v_next> -v_con),true
          ),
          '{derived_stats,dead}',to_jsonb(v_next<= -v_con),true
        ),
        '{derived_stats,death_threshold}',to_jsonb(-v_con),true
      )
      where id=v_effect.character_id;
    end if;

    if v_effect.effect_type='dot' and v_damage > 0 then
      v_damage_event := private.ir_record_damage_event_and_retest(
        v_effect.character_id,v_encounter.id,'dot',null,v_effect.source_cast_log_id,v_effect.id,
        v_damage,v_damage,v_absorbed,greatest(0,v_current-v_next),v_current,v_next
      );
    end if;

    update public.character_effects
    set last_tick_round=v_encounter.round_number,
        next_tick_round=v_encounter.round_number+1,
        remaining_rounds=greatest(0,remaining_rounds-1),
        status=case when status='active' and remaining_rounds<=1 then 'expired' else status end,
        last_tick_at=now(),updated_at=now()
    where id=v_effect.id;

    v_processed := v_processed+1;
    v_results := v_results || jsonb_build_array(jsonb_build_object(
      'effect_id',v_effect.id,'effect_key',v_effect.effect_key,
      'target_character_id',v_effect.character_id,'effect_type',v_effect.effect_type,
      'hp_before',v_current,'hp_after',v_next,'shield_absorbed',v_absorbed,'damage_event',v_damage_event,
      'remaining_rounds',greatest(0,v_effect.remaining_rounds-1)
    ));
  end loop;

  return jsonb_build_object('success',true,'encounter_id',v_encounter.id,
    'round_number',v_encounter.round_number,'phase',p_phase,
    'processed',v_processed,'results',v_results);
end;
$function$
;

CREATE OR REPLACE FUNCTION private.record_spell_damage_batch(p_log_id uuid, p_targets jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ declare v_user uuid:=auth.uid(); v_role text; v_log public.spell_cast_logs%rowtype; v_enc public.combat_encounters%rowtype; v_item jsonb; v_target uuid; v_amount numeric; v_amount_text text; v_note text; v_data jsonb; v_current numeric; v_next numeric; v_con numeric; v_remaining numeric; v_absorbed numeric; v_shield public.character_effects%rowtype; v_count integer:=0; v_results jsonb:='[]'::jsonb; v_damage_event jsonb; begin if v_user is null then raise exception '請先登入。'; end if; select role::text into v_role from public.profiles where id=v_user; if coalesce(v_role,'') not in ('gm','admin','super_admin') then raise exception '只有 GM 或管理員可以結算法術傷害。'; end if; if p_targets is null or jsonb_typeof(p_targets) is distinct from 'array' or jsonb_array_length(p_targets)<1 or jsonb_array_length(p_targets)>30 then raise exception '目標必須為 1 至 30 個的陣列。'; end if; select * into v_log from public.spell_cast_logs where id=p_log_id for update; if not found or v_log.resolution_status<>'success' then raise exception '只有已判定成功的施法可以結算傷害。'; end if;
if v_log.encounter_id is null then raise exception '施法紀錄未綁定戰鬥遭遇。'; end if;
select * into v_enc from public.combat_encounters where id=v_log.encounter_id for update;
if not found or v_enc.status<>'active' then raise exception '戰鬥不存在或已結束，不能結算法術傷害。'; end if;
if coalesce(v_role,'') not in ('admin','super_admin') and v_enc.gm_id<>v_user then raise exception '只有本場 GM 可以結算法術傷害。'; end if;
if not exists(select 1 from public.combat_participants cp where cp.encounter_id=v_enc.id and cp.character_id=v_log.character_id and cp.is_active) then raise exception '施法者不是本場有效參戰角色。'; end if; for v_item in select value from jsonb_array_elements(p_targets) loop v_target:=(v_item->>'target_character_id')::uuid; v_amount_text:=v_item->>'amount'; if v_amount_text is null or v_amount_text !~ '^[0-9]+([.][0-9]+)?$' then raise exception '傷害數值格式錯誤。'; end if; v_amount:=v_amount_text::numeric;
if not exists(select 1 from public.combat_participants cp where cp.encounter_id=v_enc.id and cp.character_id=v_target and cp.is_active) then raise exception '目標不是本場有效參戰角色：%' ,v_target; end if; if v_amount<0 then raise exception '傷害不可為負數。'; end if; v_note:=nullif(left(coalesce(v_item->>'note',''),1000),''); if exists(select 1 from public.spell_effect_resolutions where cast_log_id=p_log_id and target_character_id=v_target and effect_type='damage') then raise exception '目標 % 已經結算過此施法傷害。',v_target; end if; select character_data into v_data from public.characters where id=v_target for update; if not found or v_data#>'{derived_stats}' is null then raise exception '目標角色不存在或缺少 derived_stats：%',v_target; end if; if private.character_is_dead(v_target) then raise exception '正式死亡的角色已退出目標名單，不能再結算法術傷害。'; end if; v_current:=coalesce((v_data#>>'{derived_stats,current_hp}')::numeric,(v_data#>>'{derived_stats,HP,value}')::numeric,0); v_con:=greatest(1,coalesce((v_data#>>'{attributes,CON,value}')::numeric,(v_data#>>'{attributes,CON}')::numeric,10)); v_remaining:=v_amount; v_absorbed:=0; for v_shield in select * from public.character_effects where character_id=v_target and effect_type='shield' and status='active' and amount>0 order by created_at,id for update loop exit when v_remaining<=0; v_next:=least(v_remaining,v_shield.amount); update public.character_effects set amount=amount-v_next,status=case when amount-v_next<=0 then 'expired' else 'active' end,updated_at=now() where id=v_shield.id; v_remaining:=v_remaining-v_next; v_absorbed:=v_absorbed+v_next; end loop; v_next:=greatest(-v_con,v_current-v_remaining); perform set_config('ir.allow_character_resource_change','on',true); update public.characters set character_data=jsonb_set(jsonb_set(jsonb_set(jsonb_set(character_data,'{derived_stats,current_hp}',to_jsonb(v_next),true),'{derived_stats,incapacitated}',to_jsonb(v_next<=0 AND v_next> -v_con),true),'{derived_stats,dead}',to_jsonb(v_next<= -v_con),true),'{derived_stats,death_threshold}',to_jsonb(-v_con),true) where id=v_target;
v_damage_event := private.ir_record_damage_event_and_retest(v_target,v_log.encounter_id,'legacy_spell',v_log.combat_action_log_id,p_log_id,null,v_amount,v_amount,v_absorbed,greatest(0,v_current-v_next),v_current,v_next);
if private.character_is_dead(v_target) then perform set_config('ir.allow_lethal_spell_resolution','on',true); end if; insert into public.spell_effect_resolutions(cast_log_id,spell_id,target_character_id,effect_type,amount,effect_note,applied_by) values(p_log_id,v_log.spell_id,v_target,'damage',v_amount,v_note,v_user); v_results:=v_results||jsonb_build_array(jsonb_build_object('target_character_id',v_target,'damage',v_amount,'shield_absorbed',v_absorbed,'hp_damage',v_remaining,'hp_before',v_current,'hp_after',v_next,'damage_event',v_damage_event)); v_count:=v_count+1; end loop; return jsonb_build_object('success',true,'count',v_count,'results',v_results); end; $function$
;

CREATE OR REPLACE FUNCTION private.record_spell_effect(p_log_id uuid, p_target_character_id uuid, p_effect_type text, p_amount numeric DEFAULT NULL::numeric, p_duration_rounds integer DEFAULT NULL::integer, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ declare v_user uuid:=auth.uid(); v_role text; v_log public.spell_cast_logs%rowtype; v_enc public.combat_encounters%rowtype; v_data jsonb; v_current numeric; v_max numeric; v_next numeric; v_con numeric; v_key text; v_effect_id uuid; v_damage_event jsonb; v_remaining numeric; v_absorbed numeric:=0; v_shield public.character_effects%rowtype; begin if v_user is null then raise exception '請先登入。'; end if; select role::text into v_role from public.profiles where id=v_user; if coalesce(v_role,'') not in ('gm','admin','super_admin') then raise exception '只有 GM 或管理員可以結算法術效果。'; end if; if p_effect_type not in ('damage','heal','mp_restore','shield','control','buff','debuff','summon','utility','other') then raise exception '不支援的效果類型。'; end if; if p_amount is not null and p_amount<0 then raise exception '效果數值不可為負數。'; end if; if p_duration_rounds is not null and p_duration_rounds<0 then raise exception '持續回合不可為負數。'; end if; select * into v_log from public.spell_cast_logs where id=p_log_id for update; if not found or v_log.resolution_status<>'success' then raise exception '只有已判定成功的施法可以結算法術效果。'; end if;
if v_log.encounter_id is null then raise exception '施法紀錄未綁定戰鬥遭遇。'; end if;
select * into v_enc from public.combat_encounters where id=v_log.encounter_id for update;
if not found or v_enc.status<>'active' then raise exception '戰鬥不存在或已結束，不能結算法術效果。'; end if;
if coalesce(v_role,'') not in ('admin','super_admin') and v_enc.gm_id<>v_user then raise exception '只有本場 GM 可以結算法術效果。'; end if;
if not exists(select 1 from public.combat_participants cp where cp.encounter_id=v_enc.id and cp.character_id=v_log.character_id and cp.is_active) then raise exception '施法者不是本場有效參戰角色。'; end if; if p_effect_type in ('damage','heal','mp_restore') then if p_target_character_id is null then raise exception '此效果必須指定目標角色。'; end if; if not exists(select 1 from public.combat_participants cp where cp.encounter_id=v_enc.id and cp.character_id=p_target_character_id and cp.is_active) then raise exception '目標不是本場有效參戰角色。'; end if; select character_data into v_data from public.characters where id=p_target_character_id for update; if not found then raise exception '找不到目標角色。'; end if; if private.character_is_dead(p_target_character_id) then raise exception '正式死亡的角色已退出目標名單，不能再成為法術效果目標。'; end if; if v_data#>'{derived_stats}' is null then raise exception '目標角色缺少 derived_stats，請先修復角色數值資料。'; end if; v_con:=greatest(1,coalesce((v_data#>>'{attributes,CON,value}')::numeric,(v_data#>>'{attributes,CON}')::numeric,10)); if p_effect_type='mp_restore' then v_current:=coalesce((v_data#>>'{derived_stats,current_mp}')::numeric,(v_data#>>'{derived_stats,MP,value}')::numeric,0); v_max:=coalesce((v_data#>>'{derived_stats,max_mp}')::numeric,(v_data#>>'{derived_stats,MP,max}')::numeric,v_current); if coalesce((v_data#>>'{derived_stats,dead}')::boolean,false) then v_next:=v_current; else v_next:=least(v_max,v_current+coalesce(p_amount,0)); end if; perform set_config('ir.allow_character_resource_change','on',true); update public.characters set character_data=jsonb_set(character_data,'{derived_stats,current_mp}',to_jsonb(v_next),true) where id=p_target_character_id; elsif p_effect_type='damage' then v_current:=coalesce((v_data#>>'{derived_stats,current_hp}')::numeric,(v_data#>>'{derived_stats,HP,value}')::numeric,0); v_remaining:=coalesce(p_amount,0); for v_shield in select * from public.character_effects where character_id=p_target_character_id and effect_type='shield' and status='active' and amount>0 order by created_at,id for update loop exit when v_remaining<=0; v_next:=least(v_remaining,v_shield.amount); update public.character_effects set amount=amount-v_next,status=case when amount-v_next<=0 then 'expired' else 'active' end,updated_at=now() where id=v_shield.id; v_remaining:=v_remaining-v_next; v_absorbed:=v_absorbed+v_next; end loop; v_next:=greatest(-v_con,v_current-v_remaining); perform set_config('ir.allow_character_resource_change','on',true); update public.characters set character_data=jsonb_set(jsonb_set(jsonb_set(jsonb_set(character_data,'{derived_stats,current_hp}',to_jsonb(v_next),true),'{derived_stats,incapacitated}',to_jsonb(v_next<=0 AND v_next> -v_con),true),'{derived_stats,dead}',to_jsonb(v_next<= -v_con),true),'{derived_stats,death_threshold}',to_jsonb(-v_con),true) where id=p_target_character_id; else v_current:=coalesce((v_data#>>'{derived_stats,current_hp}')::numeric,(v_data#>>'{derived_stats,HP,value}')::numeric,0); v_max:=coalesce((v_data#>>'{derived_stats,max_hp}')::numeric,(v_data#>>'{derived_stats,HP,max}')::numeric,v_current); if coalesce((v_data#>>'{derived_stats,dead}')::boolean,false) then v_next:=v_current; else v_next:=least(v_max,v_current+coalesce(p_amount,0)); end if; perform set_config('ir.allow_character_resource_change','on',true); update public.characters set character_data=jsonb_set(jsonb_set(jsonb_set(jsonb_set(character_data,'{derived_stats,current_hp}',to_jsonb(v_next),true),'{derived_stats,incapacitated}',to_jsonb(v_next<=0 AND v_next> -v_con),true),'{derived_stats,dead}',to_jsonb(v_next<= -v_con),true),'{derived_stats,death_threshold}',to_jsonb(-v_con),true) where id=p_target_character_id; end if; end if; if p_effect_type='damage' then
v_damage_event := private.ir_record_damage_event_and_retest(p_target_character_id,v_log.encounter_id,'legacy_spell',v_log.combat_action_log_id,p_log_id,null,coalesce(p_amount,0),coalesce(p_amount,0),v_absorbed,greatest(0,v_current-v_next),v_current,v_next);
end if;
if p_effect_type='damage' and private.character_is_dead(p_target_character_id) then perform set_config('ir.allow_lethal_spell_resolution','on',true); end if; insert into public.spell_effect_resolutions(cast_log_id,spell_id,target_character_id,effect_type,amount,duration_rounds,effect_note,applied_by) values(p_log_id,v_log.spell_id,p_target_character_id,p_effect_type,p_amount,p_duration_rounds,nullif(btrim(p_note),''),v_user) returning id into v_effect_id; return jsonb_build_object('success',true,'effect_id',v_effect_id,'effect_type',p_effect_type,'target_character_id',p_target_character_id,'amount',p_amount,'new_value',v_next,'shield_absorbed',v_absorbed,'damage_event',v_damage_event); end; $function$
;

CREATE OR REPLACE FUNCTION private.resist_character_control(p_effect_id uuid, p_round_number integer, p_d20_roll integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := auth.uid();
  v_role text;
  v_effect public.character_effects%rowtype;
  v_character_id uuid;
  v_data jsonb;
  v_attrs jsonb;
  v_attr numeric;
  v_mod integer;
  v_skill integer;
  v_bonus integer;
  v_dc integer;
  v_roll integer;
  v_total integer;
  v_success boolean;
  v_remaining integer;
  v_history jsonb;
begin
  if v_user is null then raise exception '請先登入。'; end if;
  select role::text into v_role from public.profiles where id=v_user;
  if coalesce(v_role,'') not in ('gm','admin','super_admin') then
    raise exception '只有 GM 或管理員可以執行控制抵抗判定。';
  end if;
  if p_round_number is null or p_round_number<1 then
    raise exception '回合編號不合法。';
  end if;

  select character_id into v_character_id from public.character_effects where id=p_effect_id;
  if not found then raise exception '控制狀態不存在。'; end if;
  select character_data into v_data from public.characters where id=v_character_id for update;
  if not found then raise exception '找不到目標角色。'; end if;
  select * into v_effect from public.character_effects where id=p_effect_id for update;
  if not found or v_effect.character_id<>v_character_id or v_effect.status<>'active' or v_effect.effect_type<>'control' then
    raise exception '控制狀態不存在或已結束。';
  end if;
  if p_round_number<=v_effect.last_tick_round then
    raise exception '此控制狀態在該回合已判定，不能重複擲骰。';
  end if;

  v_dc := (v_effect.metadata->>'resistance_dc')::integer;
  v_skill := coalesce((v_effect.metadata->>'resistance_skill_bonus')::integer,0);
  v_bonus := coalesce((v_effect.metadata->>'resistance_modifier')::integer,0);

  v_attrs := v_data->'attributes';
  if jsonb_typeof(v_attrs->(v_effect.metadata->>'resistance_attribute'))='object' then
    v_attr := (v_attrs->(v_effect.metadata->>'resistance_attribute')->>'value')::numeric;
  else
    v_attr := (v_attrs->>(v_effect.metadata->>'resistance_attribute'))::numeric;
  end if;
  if v_attr is null then raise exception '目標角色缺少抵抗屬性。'; end if;

  -- Ignore p_d20_roll. The server is the sole authority for resistance dice.
  v_roll := private.ir_secure_d20();
  v_mod := floor((v_attr-10)/2)::integer;
  v_total := v_roll+v_mod+v_skill+v_bonus;
  v_success := v_total>=v_dc;

  v_history := coalesce(v_effect.metadata->'resistance_history','[]'::jsonb)
    || jsonb_build_array(jsonb_build_object(
      'round',p_round_number,'d20',v_roll,'attribute_value',v_attr,
      'attribute_modifier',v_mod,'skill_bonus',v_skill,
      'situational_modifier',v_bonus,'total',v_total,'dc',v_dc,
      'success',v_success
    ));

  v_remaining := greatest(0,v_effect.remaining_rounds-1);
  update public.character_effects
  set metadata=metadata||jsonb_build_object(
        'resistance_history',v_history,
        'last_resistance_check',jsonb_build_object(
          'round',p_round_number,'d20',v_roll,'total',v_total,
          'dc',v_dc,'success',v_success
        )
      ),
      last_tick_round=p_round_number,
      remaining_rounds=v_remaining,
      status=case when v_success then 'cancelled'
                  when v_remaining=0 then 'expired'
                  else 'active' end,
      updated_at=now(),
      last_tick_at=now()
  where id=p_effect_id;

  return jsonb_build_object(
    'success',true,'resisted',v_success,'d20',v_roll,
    'attribute_value',v_attr,'attribute_modifier',v_mod,
    'skill_bonus',v_skill,'situational_modifier',v_bonus,
    'total',v_total,'dc',v_dc,'remaining_rounds',v_remaining,
    'status',case when v_success then 'cancelled'
                  when v_remaining=0 then 'expired'
                  else 'active' end
  );
end;
$function$
;

CREATE OR REPLACE FUNCTION private.resolve_combat_damage(p_log_id uuid, p_raw_damage numeric, p_armor_reduction numeric DEFAULT 0, p_damage_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := auth.uid();
  v_role text;
  v_log public.combat_action_logs%rowtype;
  v_enc public.combat_encounters%rowtype;
  v_target_data jsonb;
  v_hp_before numeric;
  v_hp_after numeric;
  v_con numeric;
  v_equipment_armor numeric := 0;
  v_total_armor numeric := 0;
  v_mitigated numeric;
  v_remaining numeric;
  v_absorbed numeric := 0;
  v_take numeric;
  v_shield public.character_effects%rowtype;
  v_note text;
  v_damage_event jsonb;
begin
  if v_user is null then
    raise exception '請先登入。';
  end if;

  select role::text into v_role
  from public.profiles
  where id = v_user;

  if p_raw_damage is null or p_raw_damage < 0 or p_raw_damage > 100000 then
    raise exception '原始傷害必須介於 0 至 100000。';
  end if;

  if p_armor_reduction is null or p_armor_reduction < 0 or p_armor_reduction > 100000 then
    raise exception '額外護甲減傷必須介於 0 至 100000。';
  end if;

  select * into v_log
  from public.combat_action_logs
  where id = p_log_id
  for update;

  if not found or v_log.action_type not in ('attack','spellcasting') or v_log.result <> 'hit' then
    raise exception '只有尚未結算傷害的命中攻擊可以結算。';
  end if;

  select * into v_enc from public.combat_encounters where id=v_log.encounter_id for update;
  if not found or not (v_enc.gm_id=v_user or v_role in ('admin','super_admin')) then
    raise exception '只有此場戰鬥的 GM 或管理員可以結算傷害。';
  end if;

  if v_log.roll_data ? 'damage_resolution' then
    raise exception '此攻擊已經結算過傷害，不可重複扣除 HP。';
  end if;

  if v_log.target_character_id is null then
    raise exception '攻擊紀錄缺少目標角色。';
  end if;

  -- Lock the target row before checking life state, preventing a concurrent
  -- death update from racing with this damage settlement.
  select character_data into v_target_data
  from public.characters
  where id = v_log.target_character_id
  for update;

  if not found or v_target_data #> '{derived_stats}' is null then
    raise exception '目標角色不存在或缺少 derived_stats。';
  end if;

  if private.character_is_dead(v_log.target_character_id) then
    raise exception '目標角色已正式死亡，不能再結算對其造成的傷害。';
  end if;

  v_hp_before := coalesce(
    (v_target_data #>> '{derived_stats,current_hp}')::numeric,
    (v_target_data #>> '{derived_stats,HP,value}')::numeric,
    0
  );

  v_con := greatest(1, coalesce(
    (v_target_data #>> '{attributes,CON,value}')::numeric,
    (v_target_data #>> '{attributes,CON}')::numeric,
    10
  ));

  select coalesce(sum(i.armor_reduction), 0)
  into v_equipment_armor
  from public.character_equipment ce
  join public.character_inventory ci
    on ci.id = ce.inventory_item_id
   and ci.status = 'active'
  join public.items i
    on i.id = ci.item_id
  where ce.character_id = v_log.target_character_id;

  v_total_armor := v_equipment_armor + p_armor_reduction;
  v_mitigated := greatest(0, p_raw_damage - v_total_armor);
  v_remaining := v_mitigated;

  for v_shield in
    select *
    from public.character_effects
    where character_id = v_log.target_character_id
      and effect_type = 'shield'
      and status = 'active'
      and amount > 0
    order by created_at, id
    for update
  loop
    exit when v_remaining <= 0;

    v_take := least(v_remaining, v_shield.amount);

    update public.character_effects
    set amount = amount - v_take,
        status = case when amount - v_take <= 0 then 'expired' else 'active' end,
        updated_at = now()
    where id = v_shield.id;

    v_remaining := v_remaining - v_take;
    v_absorbed := v_absorbed + v_take;
  end loop;

  v_hp_after := greatest(-v_con, v_hp_before - v_remaining);

  perform set_config('ir.allow_character_resource_change', 'on', true);

  update public.characters
  set character_data = jsonb_set(
    jsonb_set(
      jsonb_set(
        jsonb_set(character_data, '{derived_stats,current_hp}', to_jsonb(v_hp_after), true),
        '{derived_stats,incapacitated}', to_jsonb(v_hp_after <= 0 and v_hp_after > -v_con), true
      ),
      '{derived_stats,dead}', to_jsonb(v_hp_after <= -v_con), true
    ),
    '{derived_stats,death_threshold}', to_jsonb(-v_con), true
  )
  where id = v_log.target_character_id;

  v_note := nullif(left(btrim(coalesce(p_damage_note, '')), 1000), '');

  -- Permit only this authenticated GM damage-resolution transition to finish
  -- the log that caused the target's formal death.
  if v_hp_after <= -v_con then
    perform set_config('ir.allow_dead_target_damage_settlement', 'on', true);
  end if;

  update public.combat_action_logs
  set result = 'hit_damage_applied',
      detail = concat_ws(
        '；',
        nullif(detail, ''),
        '傷害已結算：原始 ', p_raw_damage,
        '，裝備護甲減傷 ', v_equipment_armor,
        '，額外護甲減傷 ', p_armor_reduction,
        '，護盾吸收 ', v_absorbed,
        '，HP 扣除 ', v_remaining,
        '，HP ', v_hp_before, ' → ', v_hp_after,
        case when v_note is not null then '；' || v_note else '' end
      ),
      roll_data = roll_data || jsonb_build_object(
        'damage_resolution',
        jsonb_build_object(
          'raw_damage', p_raw_damage,
          'equipment_armor_reduction', v_equipment_armor,
          'manual_armor_reduction', p_armor_reduction,
          'total_armor_reduction', v_total_armor,
          'post_armor_damage', v_mitigated,
          'shield_absorbed', v_absorbed,
          'hp_damage', v_remaining,
          'hp_before', v_hp_before,
          'hp_after', v_hp_after,
          'incapacitated', v_hp_after <= 0 and v_hp_after > -v_con,
          'dead', v_hp_after <= -v_con,
          'death_threshold', -v_con,
          'note', v_note,
          'resolved_by', v_user,
          'resolved_at', now()
        )
      )
  where id = p_log_id;

  v_damage_event := private.ir_record_damage_event_and_retest(
    v_log.target_character_id, v_enc.id,
    case when v_log.action_type='spellcasting' then 'spell' else 'attack' end,
    p_log_id, null, null, p_raw_damage, v_mitigated, v_absorbed,
    greatest(0,v_hp_before-v_hp_after), v_hp_before, v_hp_after
  );

  return jsonb_build_object(
    'success', true,
    'damage_event', v_damage_event,
    'action_log_id', p_log_id,
    'raw_damage', p_raw_damage,
    'equipment_armor_reduction', v_equipment_armor,
    'manual_armor_reduction', p_armor_reduction,
    'total_armor_reduction', v_total_armor,
    'post_armor_damage', v_mitigated,
    'shield_absorbed', v_absorbed,
    'hp_damage', v_remaining,
    'hp_before', v_hp_before,
    'hp_after', v_hp_after,
    'incapacitated', v_hp_after <= 0 and v_hp_after > -v_con,
    'dead', v_hp_after <= -v_con,
    'death_threshold', -v_con
  );
end;
$function$
;

CREATE OR REPLACE FUNCTION private.tick_character_effect(p_effect_id uuid, p_round_number integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ declare v_user uuid:=auth.uid(); v_role text; v_effect public.character_effects%rowtype; v_cast public.spell_cast_logs%rowtype; v_enc public.combat_encounters%rowtype; v_data jsonb; v_current numeric; v_max numeric; v_next numeric; v_con numeric; v_remaining numeric; v_absorbed numeric:=0; v_damage_event jsonb; v_shield_amount numeric; v_shield public.character_effects%rowtype; begin if v_user is null then raise exception '請先登入。'; end if; select role::text into v_role from public.profiles where id=v_user; if coalesce(v_role,'') not in ('gm','admin','super_admin') then raise exception '只有 GM 或管理員可以推進狀態回合。'; end if; if p_round_number is null or p_round_number<1 then raise exception '回合編號必須大於 0。'; end if; select * into v_effect from public.character_effects where id=p_effect_id for update; if not found or v_effect.status<>'active' then raise exception '狀態不存在或已結束。'; end if;
if v_effect.source_cast_log_id is not null then
  select * into v_cast from public.spell_cast_logs where id=v_effect.source_cast_log_id for share;
  if not found or v_cast.encounter_id is null then raise exception '狀態來源施法紀錄不存在或未綁定戰鬥。'; end if;
  select * into v_enc from public.combat_encounters where id=v_cast.encounter_id for update;
  if not found or v_enc.status<>'active' then raise exception '狀態所屬戰鬥已結束，不能結算。'; end if;
  if coalesce(v_role,'') not in ('admin','super_admin') and v_enc.gm_id<>v_user then raise exception '只有本場 GM 可以結算此狀態。'; end if;
  if not exists(select 1 from public.combat_participants cp where cp.encounter_id=v_enc.id and cp.character_id=v_effect.character_id and cp.is_active) then raise exception '狀態目標已不在本場有效參戰名單。'; end if;
end if; if p_round_number<=v_effect.last_tick_round then raise exception '此狀態在該回合已更新，不能重複執行。'; end if; if v_effect.effect_type in ('dot','hot') then select character_data into v_data from public.characters where id=v_effect.character_id for update; if not found or v_data#>'{derived_stats}' is null then raise exception '角色數值資料不存在或缺少 derived_stats。'; end if; v_current:=coalesce((v_data#>>'{derived_stats,current_hp}')::numeric,(v_data#>>'{derived_stats,HP,value}')::numeric,0); v_con:=greatest(1,coalesce((v_data#>>'{attributes,CON,value}')::numeric,(v_data#>>'{attributes,CON}')::numeric,10)); v_max:=coalesce((v_data#>>'{derived_stats,max_hp}')::numeric,(v_data#>>'{derived_stats,HP,max}')::numeric,v_current); if v_effect.effect_type='dot' then v_remaining:=v_effect.amount; for v_shield in select * from public.character_effects where character_id=v_effect.character_id and effect_type='shield' and status='active' and amount>0 order by created_at,id for update loop exit when v_remaining<=0; v_shield_amount:=least(v_remaining,v_shield.amount); update public.character_effects set amount=amount-v_shield_amount,status=case when amount-v_shield_amount<=0 then 'expired' else 'active' end,updated_at=now() where id=v_shield.id; v_remaining:=v_remaining-v_shield_amount; v_absorbed:=v_absorbed+v_shield_amount; end loop; v_next:=greatest(-v_con,v_current-v_remaining); else if coalesce((v_data#>>'{derived_stats,dead}')::boolean,false) then v_next:=v_current; else v_next:=least(v_max,v_current+v_effect.amount); end if; end if; perform set_config('ir.allow_character_resource_change','on',true); update public.characters set character_data=jsonb_set(jsonb_set(jsonb_set(jsonb_set(character_data,'{derived_stats,current_hp}',to_jsonb(v_next),true),'{derived_stats,incapacitated}',to_jsonb(v_next<=0 AND v_next> -v_con),true),'{derived_stats,dead}',to_jsonb(v_next<= -v_con),true),'{derived_stats,death_threshold}',to_jsonb(-v_con),true) where id=v_effect.character_id; else v_current:=null; v_next:=null; end if; if v_effect.effect_type='dot' and v_effect.amount > 0 then
v_damage_event := private.ir_record_damage_event_and_retest(
v_effect.character_id,(select scl.encounter_id from public.spell_cast_logs scl where scl.id=v_effect.source_cast_log_id),
'dot',null,v_effect.source_cast_log_id,v_effect.id,v_effect.amount,v_effect.amount,v_absorbed,greatest(0,v_current-v_next),v_current,v_next
); end if;
update public.character_effects set last_tick_round=p_round_number,remaining_rounds=greatest(0,remaining_rounds-1),status=case when remaining_rounds<=1 then 'expired' else 'active' end,updated_at=now(),last_tick_at=now() where id=p_effect_id; return jsonb_build_object('success',true,'effect_id',p_effect_id,'round',p_round_number,'value_before',v_current,'value_after',v_next,'remaining_rounds',greatest(0,v_effect.remaining_rounds-1),'effect_type',v_effect.effect_type,'shield_absorbed',v_absorbed,'damage_event',v_damage_event); end; $function$
;

revoke all on function private.ir_record_damage_event_and_retest(uuid,uuid,text,uuid,uuid,uuid,numeric,numeric,numeric,numeric,numeric,numeric) from public, anon, authenticated;
